/// What `SystemClock` needs from the chip. Implement it to support another chip.
public protocol TimeDriver: AnyObject {
  /// The date of the chip. It is wrong until a time server has set it.
  var now: Timestamp { get }

  /// The difference between local time and UTC, for example 3600 in winter and 7200 in summer.
  func secondsFromUTC(at moment: Timestamp) -> Int

  /// Sets the closure that runs on the main task each time a time server has set the date.
  func start(_ onUpdate: @escaping () -> Void)

  /// Asks the time server now. `onUpdate` follows if it answers. The driver can also ask again
  /// by itself.
  func askTimeServer()
}
