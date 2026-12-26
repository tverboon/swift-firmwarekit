public struct WiFiNetwork: Sendable {
  public let ssid: String
  public let password: String

  public init(ssid: String, password: String) {
    self.ssid = ssid
    self.password = password
  }
}

public enum WiFiEvent: Equatable, Sendable, CustomStringConvertible {
  /// `attempt` starts at 1 and goes back to 1 after a successful connection.
  case connecting(attempt: Int)
  case connected(IPv4Address)
  /// The manager tries again by itself after `retryIn` seconds.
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
    case .disconnected(let reason, let retryIn): return "Wi-Fi: \(reason), trying again in \(retryIn) s"
    case .stopped: return "Wi-Fi: stopped"
    }
  }
}

/// The likely reason for a lost or failed connection. A weak signal can also cause
/// `authenticationFailed`, so it does not prove that the password is wrong.
public enum WiFiDisconnectReason: Error, Equatable, CustomStringConvertible {
  case networkNotFound
  case unsupportedSecurity
  case authenticationFailed
  case signalLost
  case other(code: Int)

  public var description: String {
    switch self {
    case .networkNotFound: return "network not found"
    case .unsupportedSecurity: return "network does not use WPA2 or newer"
    case .authenticationFailed: return "authentication failed, is the password correct?"
    case .signalLost: return "signal lost"
    case .other(let code): return "disconnected (reason \(code))"
    }
  }
}

public struct IPv4Address: Equatable, Sendable, CustomStringConvertible {
  /// First part of the address in the lowest byte, as in ESP-IDF.
  public let rawValue: UInt32

  public init(rawValue: UInt32) {
    self.rawValue = rawValue
  }

  public var description: String {
    "\(rawValue & 0xFF).\(rawValue >> 8 & 0xFF).\(rawValue >> 16 & 0xFF).\(rawValue >> 24)"
  }
}
