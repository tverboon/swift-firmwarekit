/// What `WiFiManager` needs from the radio. `ESPWiFiDriver` is the real one, and the unit
/// tests use a fake one.
public protocol WiFiDriver: AnyObject {
  /// Starts the radio. The driver runs `onEvent` on the main task, and never inside a call
  /// to `connect(to:)` or `disconnect()`.
  func start(_ onEvent: @escaping (WiFiDriverEvent) -> Void)

  /// Starts one attempt. It ends with `.gotAddress` or `.disconnected`, unless this throws.
  func connect(to network: WiFiNetwork) throws(WiFiDisconnectReason)

  /// Leaves the network or stops the attempt. `.disconnected` follows when that is done.
  func disconnect()
}

public enum WiFiDriverEvent: Sendable {
  /// The radio is ready.
  case started
  case gotAddress(IPv4Address)
  case disconnected(WiFiDisconnectReason)
}
