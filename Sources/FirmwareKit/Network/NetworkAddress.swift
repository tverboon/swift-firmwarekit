/// The IPv4 address of a device on the network, for example 192.168.1.20.
public struct NetworkAddress: Equatable, Sendable, CustomStringConvertible {
  /// The first part of the address is in the lowest byte.
  public let rawValue: UInt32

  public init(rawValue: UInt32) {
    self.rawValue = rawValue
  }

  public var description: String {
    "\(rawValue & 0xFF).\(rawValue >> 8 & 0xFF).\(rawValue >> 16 & 0xFF).\(rawValue >> 24)"
  }
}
