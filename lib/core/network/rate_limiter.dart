import 'dart:async';

typedef Clock = DateTime Function();
typedef Delay = Future<void> Function(Duration duration);

/// Serialises request *starts* so that two consecutive requests begin at
/// least [interval] apart (AlmanacStats asks for ~1 request/second).
///
/// Tasks run in FIFO order. A task that throws does not block the queue.
class RateLimiter {
  RateLimiter({this.interval = const Duration(seconds: 1), Clock? clock, Delay? delay})
    : _clock = clock ?? DateTime.now,
      _delay = delay ?? ((d) => Future<void>.delayed(d));

  final Duration interval;
  final Clock _clock;
  final Delay _delay;

  DateTime? _lastStart;
  Future<void> _tail = Future<void>.value();
  int _pending = 0;

  /// Number of tasks waiting for a slot (not counting running ones).
  int get pending => _pending;

  Future<T> schedule<T>(Future<T> Function() task) {
    final slot = Completer<void>();
    final previous = _tail;
    _tail = slot.future;
    _pending++;
    return previous.then((_) async {
      try {
        final last = _lastStart;
        if (last != null) {
          final elapsed = _clock().difference(last);
          final wait = interval - elapsed;
          if (wait > Duration.zero) await _delay(wait);
        }
        _lastStart = _clock();
      } finally {
        _pending--;
        slot.complete();
      }
      return task();
    });
  }
}
