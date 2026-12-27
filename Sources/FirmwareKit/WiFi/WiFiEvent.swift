/// What `WiFiManager` tells your program.
public enum WiFiEvent: Equatable, Sendable, CustomStringConvertible {
  /// `attempt` starts at 1 and goes back to 1 after a successful connection.
  case connecting(attempt: Int)
  case connected(NetworkAddress)
  /// The manager tries again by itself after `retryIn` seconds, or immediately if that is 0.
  case disconnected(WiFiDisconnectReason, retryIn: Int)
  /// `disconnect()` was called.
  case stopped

  public var isConnected: Bool {
    if case .connected = self { return true }
    return false
  }

  public var description: String {
    switch self {
    case .connecting(let attempt): return "Wi-Fi: connecting, attempt \(attempt)"
    case .connected(let address): return "Wi-Fi: connected, IP address \(address)"
    case .disconnected(let reason, 0): return "Wi-Fi: \(reason), trying again now"
    case .disconnected(let reason, let retryIn): return "Wi-Fi: \(reason), trying again in \(retryIn) s"
    case .stopped: return "Wi-Fi: stopped"
    }
  }
}
