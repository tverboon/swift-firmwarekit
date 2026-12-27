/// Finds the messages in a stream of bytes, such as a TCP connection.
///
/// A stream does not keep messages apart: half a message can arrive, or three at once. That is why
/// `ByteWriter.writeMessage` puts the length in front of each message. Add all bytes that arrive,
/// and then read until there are no more complete messages:
///
/// ```swift
/// var reader = MessageReader<Message>()
///
/// reader.add(receivedBytes)
/// while let message = try reader.next() {
///   handle(message)
/// }
/// ```
///
/// Use one reader for each connection. It is a `var`, because it keeps the bytes of a message that
/// is not complete yet.
public struct MessageReader<Message: Packable>: Sendable {
  private let maximumSize: Int
  private var bytes: [UInt8] = []
  /// Where the next message starts in `bytes`.
  private var position = 0

  /// `maximumSize` is the number of bytes that one message can have, without its length. It limits
  /// how much memory a sender can use, so do not make it larger than you need.
  public init(maximumSize: Int = 1024) {
    if !(1...65535).contains(maximumSize) { fail("the maximum size of a message must be 1 to 65535 bytes") }
    self.maximumSize = maximumSize
  }

  /// Adds bytes that have arrived. Call `next()` until it returns `nil` before you add more.
  public mutating func add(_ newBytes: some Sequence<UInt8>) {
    bytes.removeFirst(position)
    position = 0
    bytes.append(contentsOf: newBytes)
  }

  /// Returns the next message, or `nil` if there is no complete message yet.
  ///
  /// It skips messages with an unknown enum case, because the sender can have a newer version. It
  /// also skips empty messages: a sender can use them to show that it is still there.
  public mutating func next() throws(MessageError) -> Message? {
    while let content = try nextContent() {
      if content.isEmpty { continue }
      var reader = ByteReader(content)
      let message: Message
      do throws(UnpackError) {
        message = try reader.read()
      } catch {
        if error == .unknownCase { continue }
        throw MessageError.invalidContent
      }
      guard reader.isAtEnd else { throw .invalidContent }
      return message
    }
    return nil
  }

  /// Goes to the end of the next message and returns its bytes, without the length.
  private mutating func nextContent() throws(MessageError) -> [UInt8]? {
    guard bytes.count - position >= 2 else { return nil }
    let size = Int(UInt16(littleEndianBytes: bytes, from: position))
    // The length is enough to know this, so a long message never fills the memory.
    guard size <= maximumSize else { throw .tooLong }

    let start = position + 2
    guard bytes.count - start >= size else { return nil }
    position = start + size
    return Array(bytes[start..<position])
  }
}
