/// How long to wait after a failed attempt: 1, 2, 4... up to 30 seconds.
enum RetryPause {
  /// The first attempt is 1.
  static func seconds(afterAttempt attempt: Int) -> Int {
    min(30, 1 << min(max(attempt - 1, 0), 5))
  }
}
