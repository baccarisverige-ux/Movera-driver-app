/// A browser: its running clock (`performance.now`) does not count the
/// computer's sleep everywhere, so there is none here.
int? readRunClock() => null;
