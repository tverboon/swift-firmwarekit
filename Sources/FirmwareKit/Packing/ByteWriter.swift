/// Turns values into bytes, one after the other.
///
/// ```swift
/// var writer = ByteWriter()
/// writer.write(measurement)
/// send(writer.bytes)
/// ```
///
/// The writer is a `var`, because each `write` adds bytes to it.
public struct ByteWriter: Sendable {
  /// Everything that is written so far.
  public private(set) var bytes: [UInt8] = []

  public init() {}

  /// Adds a value.
  public mutating func write<Value: Packable>(_ value: Value) {
    value.pack(into: &self)
  }

  /// Adds these bytes as they are. The reader must know how many there are.
  public mutating func writeBytes(_ newBytes: some Sequence<UInt8>) {
    bytes.append(contentsOf: newBytes)
  }

  /// Adds a message with its length in front of it, so that a `MessageReader` can find it in a
  /// stream of bytes. The length takes 2 bytes.
  ///
  /// The receiver refuses messages that are longer than the maximum of its `MessageReader`. A message
  /// without any bytes is not possible, because it has another meaning. An enum is never empty.
  public mutating func writeMessage<Message: Packable>(_ message: Message) {
    var content = ByteWriter()
    content.write(message)
    writeMessage(content: content.bytes)
  }

  mutating func writeMessage(content: [UInt8]) {
    guard let count = UInt16(exactly: content.count), count > 0 else {
      fail("a message must have 1 to 65535 bytes")
    }
    write(count)
    writeBytes(content)
  }

  /// Adds the length of a text or list. It takes 2 bytes.
  mutating func writeCount(_ count: Int) {
    guard let count = UInt16(exactly: count) else {
      fail("a Packable text or list can have at most 65535 bytes or elements")
    }
    write(count)
  }
}
