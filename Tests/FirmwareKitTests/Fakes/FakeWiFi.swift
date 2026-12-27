@testable import FirmwareKit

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

extension NetworkAddress {
  /// 192.168.1.20
  static let test = NetworkAddress(rawValue: 0x1401_A8C0)
}

extension WiFiNetwork {
  static let home = WiFiNetwork(ssid: "home", password: "password")
  static let work = WiFiNetwork(ssid: "work", password: "password")
}
