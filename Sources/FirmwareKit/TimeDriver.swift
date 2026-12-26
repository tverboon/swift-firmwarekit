/// What `SystemClock` needs from the chip. `ESPTimeDriver` is the real one, and the unit tests
/// use a fake one.
public protocol TimeDriver: AnyObject {
  /// The date of the chip. It is wrong until a time server has set it.
  var now: Timestamp { get }

  /// The difference with UTC in our time zone, for example 3600 in winter and 7200 in summer.
  func secondsFromUTC(at moment: Timestamp) -> Int

  /// Sets the closure that runs on the main task each time a time server has set the date.
  func start(_ onUpdate: @escaping () -> Void)

  /// Asks the time server now. `onUpdate` follows if it answers.
  func askTimeServer()
}
