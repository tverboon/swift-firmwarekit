import Testing

@testable import FirmwareKit

/// A radio that does nothing by itself: the test decides what happens.
final class FakeWiFiDriver: WiFiDriver {
  enum State { case off, idle, connecting, connected, disconnecting }

  private(set) var state = State.off
  /// The names of all networks that the manager tried, in order.
  private(set) var attempts: [String] = []
  /// Set this to let the next attempt fail immediately.
  var nextError: WiFiDisconnectReason?
  private var onEvent: (WiFiDriverEvent) -> Void = { _ in }

  func start(_ onEvent: @escaping (WiFiDriverEvent) -> Void) {
    self.onEvent = onEvent
  }

  func connect(to network: WiFiNetwork) throws(WiFiDisconnectReason) {
    // The real driver refuses this too.
    #expect(state == .idle, "connect(to:) while the radio is \(state)")
    attempts.append(network.ssid)
    if let error = nextError {
      nextError = nil
      throw error
    }
    state = .connecting
  }

  func disconnect() {
    #expect(state == .connecting || state == .connected, "disconnect() while the radio is \(state)")
    state = .disconnecting
  }

  // MARK: - What the radio reports

  func becomeReady() {
    state = .idle
    onEvent(.started)
  }

  func succeed() {
    state = .connected
    onEvent(.gotAddress(.test))
  }

  /// An attempt fails, the connection is lost, or the radio is done with `disconnect()`.
  func drop(_ reason: WiFiDisconnectReason = .networkNotFound) {
    state = .idle
    onEvent(.disconnected(reason))
  }

  /// An address that was already on its way when the manager called `disconnect()`.
  func sendLateAddress() {
    onEvent(.gotAddress(.test))
  }
}

/// A `WiFiManager` with a fake radio and a fake clock.
final class FakeWiFi {
  let driver = FakeWiFiDriver()
  let manager: WiFiManager
  private(set) var events: [WiFiEvent] = []
  /// Runs after each event, like the closure of a real program.
  var onEvent: (WiFiEvent) -> Void = { _ in }
  private let clock = Clock()

  private final class Clock {
    var now: Int64 = 0
    let timers = TimerList()
  }

  init(isReady: Bool = true) {
    manager = WiFiManager(driver: driver) { [clock] milliseconds, action in
      clock.timers.add(now: clock.now, delay: Int64(milliseconds) * 1000, repeats: false, action: action)
    }
    manager.onEvent { [unowned self] event in
      events.append(event)
      onEvent(event)
    }
    if isReady { driver.becomeReady() }
  }

  /// Runs all timers of the next seconds, without waiting.
  func skip(seconds: Double) {
    let end = clock.now + Int64(seconds * 1_000_000)
    while let next = clock.timers.nextDeadline, next <= end {
      clock.now = max(clock.now, next)
      clock.timers.runDue(now: clock.now)
    }
    clock.now = end
  }
}

extension IPv4Address {
  /// 192.168.1.20
  static let test = IPv4Address(rawValue: 0x1401_A8C0)
}

extension WiFiNetwork {
  static let home = WiFiNetwork(ssid: "home", password: "password")
  static let work = WiFiNetwork(ssid: "work", password: "password")
}
