/// Why a TCP connection is closed, or cannot be made.
public enum TCPError: Error, Equatable, CustomStringConvertible {
  /// One of the two sides has closed the connection.
  case closed
  /// The connection was open, but the other side does not answer anymore. For example because it
  /// has no power or no network.
  case lost
  /// The other device answers, but nothing listens on this port.
  case refused
  /// The other device did not answer in time.
  case timedOut
  /// The name of the other device cannot be found, or there is no network to look for it.
  case unknownHost
  /// There is no network, or it cannot reach this address.
  case noNetwork
  /// Something else already listens on this port.
  case portInUse
  /// There are too many connections, or there is not enough memory.
  case noFreeSocket
  /// The other side has sent something that a `MessageServer` or `MessageClient` cannot read. It
  /// probably uses other messages.
  case invalidMessage
  /// The meaning of `code` depends on the driver.
  case other(code: Int)

  public var description: String {
    switch self {
    case .closed: return "the connection is closed"
    case .lost: return "the connection is lost"
    case .refused: return "the connection is refused"
    case .timedOut: return "there is no answer"
    case .unknownHost: return "the name of the other device is unknown"
    case .noNetwork: return "there is no network"
    case .portInUse: return "the port is already in use"
    case .noFreeSocket: return "there are too many connections"
    case .invalidMessage: return "the other side has sent an invalid message"
    case .other(let code): return "error \(code)"
    }
  }
}
