/// Injectable time source separating wall-clock UTC time from monotonic time.
///
/// Exam timing must derive countdowns from authority deadlines and elapsed
/// monotonic milliseconds so device wall-clock jumps cannot reset a live timer.
abstract interface class Clock {
  /// Current UTC timestamp.
  DateTime nowUtc();

  /// Monotonically non-decreasing elapsed milliseconds (immune to wall-clock edits).
  int monotonicMs();
}

/// Production/runtime clock backed by [DateTime.now] and a started [Stopwatch].
class SystemClock implements Clock {
  SystemClock() : _stopwatch = Stopwatch()..start();

  final Stopwatch _stopwatch;

  @override
  DateTime nowUtc() => DateTime.now().toUtc();

  @override
  int monotonicMs() => _stopwatch.elapsedMilliseconds;
}

/// Deterministic controllable clock for unit, widget, and recovery tests.
///
/// Supports advancing both wall & monotonic time together via [advance], or
/// mutating wall time independently via [jumpWallClock] to test clock tampering.
class FakeClock implements Clock {
  FakeClock({DateTime? initialUtc, int initialMonotonicMs = 0})
    : _nowUtc = (initialUtc ?? DateTime.utc(2027, 1, 10, 10, 0, 0)).toUtc(),
      _monotonicMs = initialMonotonicMs;

  DateTime _nowUtc;
  int _monotonicMs;

  @override
  DateTime nowUtc() => _nowUtc;

  @override
  int monotonicMs() => _monotonicMs;

  /// Advances both wall time and monotonic elapsed time by [duration].
  void advance(Duration duration) {
    if (duration.isNegative) {
      throw ArgumentError.value(duration, 'duration', 'Must be non-negative');
    }
    _nowUtc = _nowUtc.add(duration);
    _monotonicMs += duration.inMilliseconds;
  }

  /// Simulates the user or OS changing wall-clock time without affecting
  /// monotonic elapsed time.
  void jumpWallClock(Duration delta) {
    _nowUtc = _nowUtc.add(delta);
  }

  /// Sets the wall clock directly without altering monotonic elapsed time.
  void setWallUtc(DateTime utc) {
    _nowUtc = utc.toUtc();
  }
}

/// Computes remaining milliseconds from an authoritative snapshot and monotonic clock.
class MonotonicDeadlineAnchor {
  const MonotonicDeadlineAnchor({
    required this.authorityNowUtc,
    required this.receivedMonotonicMs,
    this.roundTripUncertaintyMs = 0,
  });

  final DateTime authorityNowUtc;
  final int receivedMonotonicMs;
  final int roundTripUncertaintyMs;

  /// Conservative estimated authority time: advances by monotonic elapsed ms
  /// plus half the RTT uncertainty so the client never over-grants time.
  DateTime estimatedAuthorityNowUtc(Clock clock) {
    final elapsedMs = clock.monotonicMs() - receivedMonotonicMs;
    final safeElapsedMs = elapsedMs < 0 ? 0 : elapsedMs;
    final halfRttMs = roundTripUncertaintyMs > 0
        ? (roundTripUncertaintyMs + 1) ~/ 2
        : 0;
    return authorityNowUtc.add(
      Duration(milliseconds: safeElapsedMs + halfRttMs),
    );
  }

  int remainingMs(DateTime deadlineUtc, Clock clock) {
    final diff = deadlineUtc
        .toUtc()
        .difference(estimatedAuthorityNowUtc(clock))
        .inMilliseconds;
    return diff > 0 ? diff : 0;
  }
}
