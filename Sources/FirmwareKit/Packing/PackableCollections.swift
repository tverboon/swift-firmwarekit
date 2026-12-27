/// The number of bytes as a `UInt16`, and then the text in UTF-8.
extension String: Packable {
  public init(from reader: inout ByteReader) throws(UnpackError) {
    let count = try reader.read(UInt16.self)
    let bytes = try reader.readBytes(count: Int(count))
    self.init(decoding: bytes, as: UTF8.self)
    // Swift replaces wrong bytes by the character �, so then the text has other bytes.
    guard utf8.elementsEqual(bytes) else { throw .invalidValue }
  }

  public func pack(into writer: inout ByteWriter) {
    writer.writeCount(utf8.count)
    writer.writeBytes(utf8)
  }
}

/// The number of elements as a `UInt16`, and then the elements.
extension Array: Packable where Element: Packable {
  public init(from reader: inout ByteReader) throws(UnpackError) {
    let count = try reader.read(UInt16.self)
    self.init()
    // Do not reserve memory for `count` elements: a wrong sender can promise more than it sends.
    for _ in 0..<count { append(try reader.read()) }
  }

  public func pack(into writer: inout ByteWriter) {
    writer.writeCount(count)
    for element in self { writer.write(element) }
  }
}

/// One byte: 0 for `nil`, or 1 with the value after it.
extension Optional: Packable where Wrapped: Packable {
  public init(from reader: inout ByteReader) throws(UnpackError) {
    self = try reader.read(Bool.self) ? .some(try reader.read()) : .none
  }

  public func pack(into writer: inout ByteWriter) {
    writer.write(self != nil)
    if let value = self { writer.write(value) }
  }
}
