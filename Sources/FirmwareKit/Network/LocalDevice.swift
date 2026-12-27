/// A device on the local network that offers a service.
public struct LocalDevice: Sendable, Equatable, CustomStringConvertible {
  /// The name of the service. For a `LocalNetwork`, this is the name of the device.
  public let name: String
  /// The name to connect to, for example "lamp-3fa2.local".
  public let host: String
  public let address: NetworkAddress
  public let port: UInt16

  public init(name: String, host: String, address: NetworkAddress, port: UInt16) {
    self.name = name
    self.host = host
    self.address = address
    self.port = port
  }

  public var description: String { "\(name) at \(host), port \(port)" }

  // Written by hand, because `==` for strings needs Unicode tables that small chips do not have.
  public static func == (left: LocalDevice, right: LocalDevice) -> Bool {
    left.name.bytesEqual(right.name) && left.host.bytesEqual(right.host) && left.address == right.address
      && left.port == right.port
  }
}

extension String {
  /// Like `==`, but without the Unicode tables that small chips do not have.
  func bytesEqual(_ other: String) -> Bool { utf8.elementsEqual(other.utf8) }
}
