/// Turns bytes back into values, in the order in which `ByteWriter` wrote them.
///
/// ```swift
/// var reader = ByteReader(bytes)
/// let measurement: Measurement = try reader.read()
/// ```
///
/// The reader is a `var`, because each `read` moves it to the next value.
///
/// It is safe to read bytes from an unknown sender: wrong bytes give an error or a wrong value, but
/// never stop the program. After an error, do not read further.
public struct ByteReader: Sendable {
  private let bytes: [UInt8]
  private var position = 0

  public init(_ bytes: [UInt8]) {
    self.bytes = bytes
  }

  /// Whether all bytes are read. If not, the sender has written more than you have read.
  public var isAtEnd: Bool { position == bytes.count }

  /// Reads the next value. Give the type if the compiler cannot know it: `read(UInt8.self)`.
  public mutating func read<Value: Packable>(_ type: Value.Type = Value.self) throws(UnpackError) -> Value {
    try Value(from: &self)
  }

  /// Reads bytes that were written with `writeBytes`.
  public mutating func readBytes(count: Int) throws(UnpackError) -> [UInt8] {
    let start = try skip(count)
    return Array(bytes[start..<position])
  }

  /// Reads all bytes of a number, the lowest one first.
  mutating func readInteger<Number: FixedWidthInteger>() throws(UnpackError) -> Number {
    let start = try skip(Number.bitWidth / 8)
    return Number(littleEndianBytes: bytes, from: start)
  }

  /// Goes `count` bytes further, and returns the position before that.
  private mutating func skip(_ count: Int) throws(UnpackError) -> Int {
    guard count >= 0, count <= bytes.count - position else { throw .tooShort }
    defer { position += count }
    return position
  }
}
