/// The raw value. This gives enums such as `enum Color: UInt8, Packable` all they need.
extension Packable where Self: RawRepresentable, RawValue: Packable {
  public init(from reader: inout ByteReader) throws(UnpackError) {
    guard let value = Self(rawValue: try reader.read()) else { throw .unknownCase }
    self = value
  }

  public func pack(into writer: inout ByteWriter) {
    writer.write(rawValue)
  }
}
