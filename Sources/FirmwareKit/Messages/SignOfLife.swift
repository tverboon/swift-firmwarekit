/// An empty message that both sides send again and again, so that they notice it when the other side
/// has no power or no network. TCP itself can need minutes for that.
enum SignOfLife {
  /// Only a length of 0.
  static let bytes: [UInt8] = [0, 0]
  /// In milliseconds.
  static let interval = 10_000
  /// After this many microseconds without any bytes, the other side is gone.
  static let limit: Int64 = 25_000_000
}
