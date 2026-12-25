import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goalpulse/core/cache/cache_store.dart';
import 'package:goalpulse/core/error/app_exception.dart';
import 'package:goalpulse/core/network/api_client.dart';
import 'package:goalpulse/core/network/rate_limiter.dart';
import 'package:goalpulse/data/models/match.dart';
import 'package:goalpulse/data/sources/almanac_stats_data_source.dart';

import 'helpers.dart';

/// Answers every request from a callback; counts calls.
class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.handler);

  final FutureOr<ResponseBody> Function(RequestOptions options) handler;
  final List<Uri> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options.uri);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody jsonBody(String body, [int status = 200]) => ResponseBody.fromString(
  body,
  status,
  headers: {
    Headers.contentTypeHeader: ['application/json'],
  },
);

void main() {
  group('RateLimiter', () {
    test('spaces request starts by the interval using an injected clock', () async {
      var now = DateTime(2026, 1, 1, 12);
      final waits = <Duration>[];
      final limiter = RateLimiter(
        interval: const Duration(seconds: 1),
        clock: () => now,
        delay: (d) async {
          waits.add(d);
          now = now.add(d);
        },
      );
      final starts = <DateTime>[];
      await Future.wait([
        for (var i = 0; i < 4; i++)
          limiter.schedule(() async {
            starts.add(now);
            return i;
          }),
      ]);
      expect(starts.length, 4);
      for (var i = 1; i < starts.length; i++) {
        expect(starts[i].difference(starts[i - 1]), greaterThanOrEqualTo(const Duration(seconds: 1)));
      }
      expect(waits.length, 3, reason: 'the first request does not wait');
      expect(limiter.pending, 0);
    });

    test('no wait when the previous request was long enough ago', () async {
      var now = DateTime(2026, 1, 1, 12);
      final waits = <Duration>[];
      final limiter = RateLimiter(
        interval: const Duration(seconds: 1),
        clock: () => now,
        delay: (d) async => waits.add(d),
      );
      await limiter.schedule(() async => 1);
      now = now.add(const Duration(seconds: 5));
      await limiter.schedule(() async => 2);
      expect(waits, isEmpty);
    });

    test('a failing task does not block the queue and keeps FIFO order', () async {
      final limiter = RateLimiter(interval: const Duration(milliseconds: 30));
      final order = <int>[];
      final f1 = limiter.schedule<int>(() async {
        order.add(1);
        throw StateError('boom');
      });
      final f2 = limiter.schedule(() async {
        order.add(2);
        return 2;
      });
      await expectLater(f1, throwsStateError);
      expect(await f2, 2);
      expect(order, [1, 2]);
    });

    test('real-time spacing is at least the interval', () async {
      final limiter = RateLimiter(interval: const Duration(milliseconds: 120));
      final sw = Stopwatch()..start();
      final times = <int>[];
      await Future.wait([for (var i = 0; i < 3; i++) limiter.schedule(() async => times.add(sw.elapsedMilliseconds))]);
      expect(times[1] - times[0], greaterThanOrEqualTo(110));
      expect(times[2] - times[1], greaterThanOrEqualTo(110));
    });
  });

  group('Cache stores', () {
    test('memory cache is LRU-bounded', () async {
      final mem = MemoryCacheStore(maxEntries: 2);
      final now = DateTime.now();
      await mem.put('a', CacheEntry(body: 'A', storedAt: now));
      await mem.put('b', CacheEntry(body: 'B', storedAt: now));
      await mem.get('a'); // a is now most recent
      await mem.put('c', CacheEntry(body: 'C', storedAt: now));
      expect(await mem.get('b'), isNull);
      expect((await mem.get('a'))?.body, 'A');
      expect((await mem.get('c'))?.body, 'C');
    });

    test('entry freshness follows the TTL', () {
      final t = DateTime(2026, 1, 1, 12);
      final e = CacheEntry(body: '', storedAt: t);
      expect(e.isFresh(const Duration(seconds: 30), t.add(const Duration(seconds: 29))), isTrue);
      expect(e.isFresh(const Duration(seconds: 30), t.add(const Duration(seconds: 31))), isFalse);
    });

    test('disk cache round-trips and clears', () async {
      final dir = await Directory.systemTemp.createTemp('gp_cache_test');
      addTearDown(() => dir.delete(recursive: true));
      final disk = DiskCacheStore(() async => dir);
      final stored = DateTime.fromMillisecondsSinceEpoch(1766680000000);
      await disk.put('/v1/live', CacheEntry(body: '{"data":[]}', storedAt: stored));
      final back = await disk.get('/v1/live');
      expect(back?.body, '{"data":[]}');
      expect(back?.storedAt, stored);
      expect(await disk.get('/v1/other'), isNull);
      expect(DiskCacheStore.fileNameFor('/v1/live'), DiskCacheStore.fileNameFor('/v1/live'));
      expect(DiskCacheStore.fileNameFor('/v1/live'), isNot(DiskCacheStore.fileNameFor('/v1/live?x=1')));
      await disk.clear();
      expect(await disk.get('/v1/live'), isNull);
    });
  });

  group('ApiClient', () {
    late DateTime now;
    late FakeAdapter adapter;
    late ApiClient client;
    late MemoryCacheStore memory;
    late MemoryCacheStore disk;
    var fail = false;

    setUp(() {
      now = DateTime(2026, 12, 25, 12);
      fail = false;
      adapter = FakeAdapter((o) {
        if (fail) {
          throw DioException.connectionError(requestOptions: o, reason: 'offline');
        }
        if (o.path.contains('missing')) return jsonBody('{"error":"team not found"}', 404);
        return jsonBody(fixtureBody('live'));
      });
      memory = MemoryCacheStore();
      disk = MemoryCacheStore(); // stands in for the disk layer
      client = ApiClient(
        dio: Dio(BaseOptions(baseUrl: 'https://api.example.test'))..httpClientAdapter = adapter,
        limiter: RateLimiter(interval: Duration.zero),
        memory: memory,
        disk: disk,
        clock: () => now,
      );
    });

    test('serves fresh cache without a second request', () async {
      await client.getData('/v1/live', ttl: const Duration(seconds: 30));
      now = now.add(const Duration(seconds: 10));
      await client.getData('/v1/live', ttl: const Duration(seconds: 30));
      expect(adapter.requests.length, 1);
    });

    test('refetches after the TTL and when forced', () async {
      await client.getData('/v1/live', ttl: const Duration(seconds: 30));
      now = now.add(const Duration(seconds: 31));
      await client.getData('/v1/live', ttl: const Duration(seconds: 30));
      expect(adapter.requests.length, 2);
      await client.getData('/v1/live', ttl: const Duration(seconds: 30), force: true);
      expect(adapter.requests.length, 3);
    });

    test('falls back to the disk layer after memory is cleared', () async {
      await client.getData('/v1/live', ttl: const Duration(minutes: 5));
      await memory.clear();
      await client.getData('/v1/live', ttl: const Duration(minutes: 5));
      expect(adapter.requests.length, 1);
    });

    test('serves stale data offline and flags it', () async {
      await client.getData('/v1/live', ttl: const Duration(seconds: 30));
      now = now.add(const Duration(minutes: 10));
      fail = true;
      final data = await client.getData('/v1/live', ttl: const Duration(seconds: 30));
      expect(data, isA<List>());
      expect(client.offline.value, isTrue);
      fail = false;
      await client.getData('/v1/live', ttl: const Duration(seconds: 30), force: true);
      expect(client.offline.value, isFalse);
    });

    test('throws NetworkException offline with nothing cached', () async {
      fail = true;
      await expectLater(client.getData('/v1/live', ttl: const Duration(seconds: 30)), throwsA(isA<NetworkException>()));
    });

    test('maps 404 with the API error message', () async {
      await expectLater(
        client.getData('/v1/team/missing', ttl: const Duration(hours: 1)),
        throwsA(isA<NotFoundException>().having((e) => e.message, 'message', 'team not found')),
      );
    });

    test('de-duplicates concurrent identical requests', () async {
      await Future.wait([
        client.getData('/v1/live', ttl: const Duration(seconds: 30)),
        client.getData('/v1/live', ttl: const Duration(seconds: 30)),
        client.getData('/v1/live', ttl: const Duration(seconds: 30)),
      ]);
      expect(adapter.requests.length, 1);
    });

    test('cache keys ignore null params and sort the rest', () {
      expect(
        ApiClient.keyFor('/v1/matches', {'scope': 'live', 'date': null, 'league': 'a b'}),
        '/v1/matches?league=a+b&scope=live',
      );
    });

    test('data source builds query parameters and parses models', () async {
      final source = AlmanacStatsDataSource(client, clock: () => now);
      final list = await source.matches(
        scope: MatchScope.finished,
        date: DateTime(2026, 12, 21),
        league: 'premier-league',
      );
      expect(list, isNotEmpty);
      final uri = adapter.requests.single;
      expect(uri.path, '/v1/matches');
      expect(uri.queryParameters, containsPair('scope', 'finished'));
      expect(uri.queryParameters, containsPair('date', '2026-12-21'));
      expect(uri.queryParameters, containsPair('league', 'premier-league'));
      expect(uri.queryParameters, containsPair('limit', '200'));
    });
  });
}
