/// The clock of the board. A time server on the internet sets it.
///
/// Create one clock, and use it only on the main task. Without a battery, a board does not know
/// the date after it has lost power.
public final class SystemClock {
  private let driver: any TimeDriver
  private var handler: ((Timestamp) -> Void)?

  /// Creates a clock with your own driver. The module for your chip can have a shorter `init`.
  public init(driver: any TimeDriver) {
    self.driver = driver
    driver.start { self.didUpdate() }
  }

  /// Whether a clock with this date has been set. A board without the date starts in the past,
  /// usually in 1970.
  public static func isSet(_ date: Timestamp) -> Bool {
    date.timeIntervalSince1970 > 1_767_225_600  // the start of 2026
  }

  /// This moment, or `nil` if the date is not known yet. Use it to compare and calculate.
  public var now: Timestamp? {
    let now = driver.now
    return Self.isSet(now) ? now : nil
  }

  /// The local date and time, or `nil` if the date is not known yet. Use it to show the time.
  public var localNow: DateTime? {
    guard let now else { return nil }
    return localTime(at: now)
  }

  /// The local date and time at another moment.
  public func localTime(at moment: Timestamp) -> DateTime {
    DateTime(moment, secondsFromUTC: driver.secondsFromUTC(at: moment))
  }

  /// Sets the closure that runs on the main task each time the time server has answered.
  public func onUpdate(_ handler: @escaping (Timestamp) -> Void) {
    self.handler = handler
  }

  /// Asks the time server now. Call it when Wi-Fi is connected.
  public func update() {
    driver.askTimeServer()
  }

  private func didUpdate() {
    if let now { handler?(now) }
  }
}
