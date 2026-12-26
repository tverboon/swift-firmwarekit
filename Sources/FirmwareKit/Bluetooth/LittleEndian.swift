/// Numbers as bytes for Bluetooth, with the lowest byte first.
extension FixedWidthInteger {
  /// All bytes of this number.
  public var littleEndianBytes: [UInt8] {
    (0..<Self.bitWidth / 8).map { UInt8(truncatingIfNeeded: self >> (8 * $0)) }
  }

  /// Uses as many bytes as this type has, from `start`. There must be enough of them.
  public init(littleEndianBytes bytes: [UInt8], from start: Int) {
    self = 0
    for index in 0..<Self.bitWidth / 8 {
      self |= Self(truncatingIfNeeded: bytes[start + index]) << (8 * index)
    }
  }
}
