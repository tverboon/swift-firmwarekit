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
    onEvent(.ready)
  }

  func succeed() {
    state = .connected
    onEvent(.connected(.test))
  }

  /// An attempt fails, the connection is lost, or the radio is done with `disconnect()`.
  func drop(_ reason: WiFiDisconnectReason = .networkNotFound) {
    state = .idle
    onEvent(.disconnected(reason))
  }

  /// An address that was already on its way when the manager called `disconnect()`.
  func sendLateAddress() {
    onEvent(.connected(.test))
  }
}
