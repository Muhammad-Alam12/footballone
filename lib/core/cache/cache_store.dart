import 'dart:collection';
import 'dart:convert';
import 'dart:io';

/// One cached HTTP body with the time it was stored.
class CacheEntry {
  const CacheEntry({required this.body, required this.storedAt});

  final String body;
  final DateTime storedAt;

  /// Fresh while younger than [ttl]. An entry stamped in the future (the
  /// device clock was moved back) is treated as expired, so it can never be
  /// served as fresh forever.
  bool isFresh(Duration ttl, DateTime now) {
    final age = now.difference(storedAt);
    return !age.isNegative && age < ttl;
  }
}

/// Key/value storage for raw response bodies.
abstract class CacheStore {
  Future<CacheEntry?> get(String key);
  Future<void> put(String key, CacheEntry entry);
  Future<void> remove(String key);
  Future<void> clear();
}

/// Small LRU cache kept in memory for the life of the process.
class MemoryCacheStore implements CacheStore {
  MemoryCacheStore({this.maxEntries = 150});

  final int maxEntries;
  final LinkedHashMap<String, CacheEntry> _map = LinkedHashMap();

  int get length => _map.length;

  @override
  Future<CacheEntry?> get(String key) async {
    final entry = _map.remove(key);
    if (entry != null) _map[key] = entry; // mark as recently used
    return entry;
  }

  @override
  Future<void> put(String key, CacheEntry entry) async {
    _map.remove(key);
    _map[key] = entry;
    while (_map.length > maxEntries) {
      _map.remove(_map.keys.first);
    }
  }

  @override
  Future<void> remove(String key) async => _map.remove(key);

  @override
  Future<void> clear() async => _map.clear();
}

/// Persists bodies as files so the app can show the last data offline.
class DiskCacheStore implements CacheStore {
  DiskCacheStore(this._directory);

  final Future<Directory> Function() _directory;
  Directory? _dir;

  Future<Directory> _resolve() async {
    final existing = _dir;
    if (existing != null) return existing;
    final dir = await _directory();
    if (!await dir.exists()) await dir.create(recursive: true);
    return _dir = dir;
  }

  /// Stable file name for a key: two 32-bit FNV-1a hashes (different
  /// offsets) give 64 bits, which is plenty for an HTTP cache.
  static String fileNameFor(String key) {
    final bytes = utf8.encode(key);
    String fnv(int offset) {
      var hash = offset;
      for (final b in bytes) {
        hash ^= b;
        hash = (hash * 16777619) & 0xFFFFFFFF;
      }
      return hash.toRadixString(16).padLeft(8, '0');
    }

    return '${fnv(0x811c9dc5)}${fnv(0x01000193)}.json';
  }

  Future<File> _file(String key) async => File('${(await _resolve()).path}/${fileNameFor(key)}');

  @override
  Future<CacheEntry?> get(String key) async {
    try {
      final file = await _file(key);
      if (!await file.exists()) return null;
      final map = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      if (map['k'] != key) return null; // hash collision guard
      return CacheEntry(body: map['b'] as String, storedAt: DateTime.fromMillisecondsSinceEpoch(map['t'] as int));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> put(String key, CacheEntry entry) async {
    try {
      final file = await _file(key);
      await file.writeAsString(jsonEncode({'k': key, 't': entry.storedAt.millisecondsSinceEpoch, 'b': entry.body}));
    } catch (_) {
      // Disk caching is best effort.
    }
  }

  @override
  Future<void> remove(String key) async {
    try {
      final file = await _file(key);
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  @override
  Future<void> clear() async {
    try {
      final dir = await _resolve();
      await for (final entity in dir.list()) {
        if (entity is File) await entity.delete();
      }
    } catch (_) {}
  }
}
