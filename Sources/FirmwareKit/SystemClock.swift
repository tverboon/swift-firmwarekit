/// The clock of the board. A time server on the internet sets it.
///
/// Create one clock, and use it only on the main task. The board keeps the time when it
/// restarts, but not when it loses power.
public final class SystemClock {
  private let driver: any TimeDriver
  private var handler: ((Timestamp) -> Void)?

  /// The firmware uses `SystemClock(timeZone:)`.
  public init(driver: any TimeDriver) {
    self.driver = driver
    driver.start { self.didUpdate() }
  }

  /// Whether a clock with this date has been set. After losing power, the board starts in 1970.
  public static func isSet(_ date: Timestamp) -> Bool {
    date.timeIntervalSince1970 > 1_767_225_600  // the start of 2026
  }

  /// This moment, or `nil` if the board does not know it yet. Use it to compare and calculate.
  public var now: Timestamp? {
    let now = driver.now
    return Self.isSet(now) ? now : nil
  }

  /// The date and time now in our time zone, or `nil` if the board does not know it yet.
  public var localNow: DateTime? {
    guard let now else { return nil }
    return localTime(at: now)
  }

  /// The date and time in our time zone at another moment.
  public func localTime(at moment: Timestamp) -> DateTime {
    DateTime(moment, secondsFromUTC: driver.secondsFromUTC(at: moment))
  }

  /// Sets the closure that runs on the main task each time the time server has answered.
  public func onUpdate(_ handler: @escaping (Timestamp) -> Void) {
    self.handler = handler
  }

  /// Asks the time server now. Call it when Wi-Fi is connected. After the first time, the board
  /// also asks again by itself.
  public func update() {
    driver.askTimeServer()
  }

  private func didUpdate() {
    if let now { handler?(now) }
  }
}
