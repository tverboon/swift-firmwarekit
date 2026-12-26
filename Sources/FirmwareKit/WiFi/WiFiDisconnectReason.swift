/// The likely reason for a lost or failed connection. A weak signal can also cause
/// `authenticationFailed`, so it does not prove that the password is wrong.
public enum WiFiDisconnectReason: Error, Equatable, CustomStringConvertible {
  case networkNotFound
  case unsupportedSecurity
  case authenticationFailed
  case signalLost
  /// The router refused the connection, or did not answer.
  ///
  /// This is normal for the first attempt after a restart without `WiFiManager.disconnect()`, for
  /// example after a power loss. The router then still remembers the previous connection, and
  /// ends it. The next attempt usually works, so `WiFiManager` makes it immediately.
  case refused
  /// The meaning of `code` depends on the driver.
  case other(code: Int)

  public var description: String {
    switch self {
    case .networkNotFound: return "network not found"
    case .unsupportedSecurity: return "network does not use WPA2 or newer"
    case .authenticationFailed: return "authentication failed, is the password correct?"
    case .signalLost: return "signal lost"
    case .refused: return "refused by the router"
    case .other(let code): return "disconnected (reason \(code))"
    }
  }
}
