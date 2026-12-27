/// Why bytes cannot be turned into a value.
public enum UnpackError: Error, Equatable, CustomStringConvertible {
  /// There are fewer bytes than the value needs.
  case tooShort
  /// The bytes have no meaning for this type, for example 2 for a `Bool`.
  case invalidValue
  /// The number of this enum case is unknown. The sender can have a newer version.
  case unknownCase

  public var description: String {
    switch self {
    case .tooShort: return "there are not enough bytes"
    case .invalidValue: return "the bytes are not a valid value"
    case .unknownCase: return "the number of the enum case is unknown"
    }
  }
}
