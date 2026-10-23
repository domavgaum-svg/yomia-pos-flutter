abstract class Clock {
  const Clock();

  DateTime now();

  int nowEpochMs() => now().millisecondsSinceEpoch;
}

class SystemClock extends Clock {
  const SystemClock();

  @override
  DateTime now() => DateTime.now().toUtc();
}

class FakeClock extends Clock {
  FakeClock([DateTime? initialTime])
      : _currentTime = (initialTime ?? DateTime.utc(2026, 10, 23, 12, 0, 0)).toUtc();

  DateTime _currentTime;

  @override
  DateTime now() => _currentTime;

  void advance(Duration duration) {
    _currentTime = _currentTime.add(duration);
  }

  void setNow(DateTime dateTime) {
    _currentTime = dateTime.toUtc();
  }
}
