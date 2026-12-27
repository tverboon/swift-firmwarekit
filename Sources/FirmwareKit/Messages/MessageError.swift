/// Why `MessageReader` cannot read a message.
public enum MessageError: Error, Equatable, CustomStringConvertible {
  /// The message is longer than the maximum. It is impossible to continue after this, so close the
  /// connection.
  case tooLong
  /// The content is not a valid message. The sender probably has other fields, or uses another
  /// protocol. `MessageReader` can continue with the message after it.
  case invalidContent

  public var description: String {
    switch self {
    case .tooLong: return "the message is too long"
    case .invalidContent: return "the content of the message is not valid"
    }
  }
}
