import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../cache/cache_store.dart';
import '../error/app_exception.dart';
import 'rate_limiter.dart';

/// HTTP client with a rate limiter, a two-level cache (memory + disk),
/// in-flight de-duplication and an offline fallback to stale cache.
class ApiClient {
  ApiClient({
    required Dio dio,
    required RateLimiter limiter,
    required CacheStore memory,
    CacheStore? disk,
    Clock? clock,
  }) : _dio = dio,
       _limiter = limiter,
       _memory = memory,
       _disk = disk,
       _clock = clock ?? DateTime.now;

  final Dio _dio;
  final RateLimiter _limiter;
  final CacheStore _memory;
  final CacheStore? _disk;
  final Clock _clock;
  final Map<String, Future<String>> _inFlight = {};

  /// True while the app is showing cached data because the network failed.
  final ValueNotifier<bool> offline = ValueNotifier<bool>(false);

  /// Number of real network requests made (useful for tests and debugging).
  int networkRequests = 0;

  static String keyFor(String path, Map<String, dynamic>? query) {
    final params = (query ?? const {}).entries.where((e) => e.value != null && '${e.value}'.isNotEmpty).toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    if (params.isEmpty) return path;
    return '$path?${params.map((e) => '${e.key}=${Uri.encodeQueryComponent('${e.value}')}').join('&')}';
  }

  /// Returns the `data` member of the JSON response at [path].
  Future<dynamic> getData(String path, {Map<String, dynamic>? query, required Duration ttl, bool force = false}) async {
    final body = await getBody(path, query: query, ttl: ttl, force: force);
    final dynamic decoded;
    try {
      decoded = jsonDecode(body);
    } catch (_) {
      throw const ParseException();
    }
    if (decoded is Map && decoded.containsKey('data')) return decoded['data'];
    if (decoded is Map && decoded['error'] != null) {
      throw ServerException('${decoded['error']}');
    }
    return decoded;
  }

  Future<String> getBody(String path, {Map<String, dynamic>? query, required Duration ttl, bool force = false}) async {
    final key = keyFor(path, query);
    final now = _clock();

    if (!force) {
      final mem = await _memory.get(key);
      if (mem != null && mem.isFresh(ttl, now)) return mem.body;
      final disk = await _disk?.get(key);
      if (disk != null && disk.isFresh(ttl, now)) {
        await _memory.put(key, disk);
        return disk.body;
      }
    }

    final running = _inFlight[key];
    if (running != null) return running;

    final future = _fetch(key, path, query);
    _inFlight[key] = future;
    try {
      return await future;
    } finally {
      _inFlight.remove(key);
    }
  }

  Future<String> _fetch(String key, String path, Map<String, dynamic>? query) async {
    try {
      final response = await _limiter.schedule(() {
        networkRequests++;
        return _dio.get<String>(
          path,
          queryParameters: query == null
              ? null
              : {
                  for (final e in query.entries)
                    if (e.value != null && '${e.value}'.isNotEmpty) e.key: '${e.value}',
                },
          options: Options(responseType: ResponseType.plain),
        );
      });
      final body = response.data ?? '';
      final entry = CacheEntry(body: body, storedAt: _clock());
      await _memory.put(key, entry);
      await _disk?.put(key, entry);
      offline.value = false;
      return body;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status != null) {
        if (status == 404) throw NotFoundException(_errorMessage(e) ?? 'Not found.');
        if (status == 429) {
          final stale = await _stale(key);
          if (stale != null) return stale;
          throw const ServerException('The data service is busy. Please try again in a moment.', statusCode: 429);
        }
        if (status >= 500) {
          final stale = await _stale(key);
          if (stale != null) return stale;
        }
        throw ServerException(_errorMessage(e) ?? 'Server error ($status).', statusCode: status);
      }
      final stale = await _stale(key);
      if (stale != null) {
        offline.value = true;
        return stale;
      }
      offline.value = true;
      throw const NetworkException();
    }
  }

  Future<String?> _stale(String key) async {
    final mem = await _memory.get(key);
    if (mem != null) return mem.body;
    final disk = await _disk?.get(key);
    return disk?.body;
  }

  String? _errorMessage(DioException e) {
    final data = e.response?.data;
    if (data is String && data.isNotEmpty) {
      try {
        final decoded = jsonDecode(data);
        if (decoded is Map && decoded['error'] != null) return '${decoded['error']}';
      } catch (_) {}
    }
    return null;
  }

  Future<void> clearCache() async {
    await _memory.clear();
    await _disk?.clear();
  }
}
