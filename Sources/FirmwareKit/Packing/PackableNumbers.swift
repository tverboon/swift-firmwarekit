// `Int` and `UInt` are missing on purpose: their size depends on the chip.
extension Int8: Packable {}
extension Int16: Packable {}
extension Int32: Packable {}
extension Int64: Packable {}
extension UInt8: Packable {}
extension UInt16: Packable {}
extension UInt32: Packable {}
extension UInt64: Packable {}

/// All bytes of the number, with the lowest byte first.
extension Packable where Self: FixedWidthInteger {
  public init(from reader: inout ByteReader) throws(UnpackError) {
    self = try reader.readInteger()
  }

  public func pack(into writer: inout ByteWriter) {
    writer.writeBytes(littleEndianBytes)
  }
}

/// 4 bytes, without any rounding.
extension Float: Packable {
  public init(from reader: inout ByteReader) throws(UnpackError) {
    self.init(bitPattern: try reader.read())
  }

  public func pack(into writer: inout ByteWriter) {
    writer.write(bitPattern)
  }
}

/// 8 bytes, without any rounding.
extension Double: Packable {
  public init(from reader: inout ByteReader) throws(UnpackError) {
    self.init(bitPattern: try reader.read())
  }

  public func pack(into writer: inout ByteWriter) {
    writer.write(bitPattern)
  }
}

/// One byte: 0 or 1.
extension Bool: Packable {
  public init(from reader: inout ByteReader) throws(UnpackError) {
    switch try reader.read(UInt8.self) {
    case 0: self = false
    case 1: self = true
    default: throw .invalidValue
    }
  }

  public func pack(into writer: inout ByteWriter) {
    writer.write(UInt8(self ? 1 : 0))
  }
}
