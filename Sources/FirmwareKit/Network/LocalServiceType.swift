/// What a device offers on the local network, for example `"_lamp._tcp"`.
///
/// Choose a name yourself, with at most 15 letters, digits and hyphens. Devices find each other if
/// they use the same one.
public struct LocalServiceType: Sendable, ExpressibleByStringLiteral, CustomStringConvertible {
  /// For example `_lamp`.
  public let name: String
  /// `_tcp` or `_udp`.
  public let transport: String

  /// Stops the program if the text is not a valid type.
  public init(_ text: String) {
    let parts = text.utf8.split(separator: UInt8(ascii: "."), omittingEmptySubsequences: false)
    guard parts.count == 2, parts[0].first == UInt8(ascii: "_"),
      NetworkName.isValid(parts[0].dropFirst(), maximumLength: 15),
      parts[1].elementsEqual("_tcp".utf8) || parts[1].elementsEqual("_udp".utf8)
    else {
      fail("a service type must look like _lamp._tcp, with at most 15 letters, digits and hyphens")
    }
    name = String(decoding: parts[0], as: UTF8.self)
    transport = String(decoding: parts[1], as: UTF8.self)
  }

  public init(stringLiteral value: String) { self.init(value) }

  public var description: String { "\(name).\(transport)" }
}
