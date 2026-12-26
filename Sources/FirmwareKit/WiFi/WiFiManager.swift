/// Connects to a Wi-Fi network and keeps it connected.
///
/// It never gives up: after a failure it waits 1, 2, 4... up to 30 seconds and tries again. Only if
/// the first attempt is `.refused`, the second one follows immediately.
/// Create one manager, use it only on the main task, and end the program with `WorkQueue.main.runForever()`.
public final class WiFiManager {
  private enum Link {
    /// The radio is starting.
    case starting
    case down
    /// Connecting or connected.
    case active
    /// Waiting until the driver has disconnected.
    case leaving
  }

  private let driver: any WiFiDriver
  private let after: (Int, @escaping () -> Void) -> TimerList.Timer
  private var handler: ((WiFiEvent) -> Void)?
  /// The network to be on, or `nil` to stay offline.
  private var network: WiFiNetwork?
  private var link = Link.starting
  private var attempt = 0
  /// The first attempt was refused, so the second one came without a pause.
  private var hasSkippedPause = false
  private var retryTimer: TimerList.Timer?

  /// Creates a manager with your own driver. The module for your chip can have a shorter `init`.
  public convenience init(driver: any WiFiDriver) {
    self.init(driver: driver, after: WorkQueue.main.after)
  }

  /// `after` runs a closure once, after some milliseconds.
  init(
    driver: any WiFiDriver,
    after: @escaping (_ milliseconds: Int, _ action: @escaping () -> Void) -> TimerList.Timer
  ) {
    self.driver = driver
    self.after = after
    driver.start { self.handle($0) }
  }

  /// Sets the closure that gets all events, on the main task. Replaces the previous one.
  public func onEvent(_ handler: @escaping (WiFiEvent) -> Void) {
    self.handler = handler
  }

  /// Connects to a network, and leaves the current one if needed.
  public func connect(to network: WiFiNetwork) {
    guard (1...32).contains(network.ssid.utf8.count) else {
      fail("a Wi-Fi name must have 1 to 32 bytes")
    }
    guard (8...63).contains(network.password.utf8.count) else {
      fail("a Wi-Fi password must have 8 to 63 characters")
    }

    self.network = network
    resetAttempts()
    cancelRetry()

    switch link {
    case .down: makeAttempt()
    case .active: leave()
    case .starting, .leaving: break
    }
    // In the last three cases, the next driver event makes the first attempt.
  }

  /// Disconnects and stays offline until `connect(to:)` is called.
  public func disconnect() {
    guard network != nil else { return }
    network = nil
    cancelRetry()
    if link == .active { leave() }
    handler?(.stopped)
  }

  // MARK: - Connecting

  private func handle(_ event: WiFiDriverEvent) {
    switch event {
    case .ready:
      link = .down
      makeAttempt()

    case .connected(let address):
      guard link == .active else { return }
      resetAttempts()
      cancelRetry()
      handler?(.connected(address))

    case .disconnected(let reason):
      let wasLeaving = link == .leaving
      link = .down
      if wasLeaving {
        makeAttempt()
      } else {
        retryLater(reason)
      }
    }
  }

  // The closure can call `connect(to:)` and `disconnect()`, so call it last.

  private func makeAttempt() {
    guard let network else { return }
    attempt += 1
    do throws(WiFiDisconnectReason) {
      try driver.connect(to: network)
      link = .active
      handler?(.connecting(attempt: attempt))
    } catch {
      retryLater(error)
    }
  }

  private func leave() {
    link = .leaving
    driver.disconnect()
  }

  private func retryLater(_ reason: WiFiDisconnectReason) {
    guard network != nil else { return }
    let seconds: Int
    if reason == .refused, attempt == 1 {
      hasSkippedPause = true
      seconds = 0
    } else {
      seconds = RetryPause.seconds(afterAttempt: hasSkippedPause ? attempt - 1 : attempt)
    }
    cancelRetry()
    retryTimer = after(seconds * 1000) { self.makeAttempt() }
    handler?(.disconnected(reason, retryIn: seconds))
  }

  private func resetAttempts() {
    attempt = 0
    hasSkippedPause = false
  }

  private func cancelRetry() {
    retryTimer?.cancel()
    retryTimer = nil
  }
}
