extension [UInt8] {
  /// A Bluetooth ID for the tests.
  static func id(_ number: UInt8) -> [UInt8] { [UInt8](repeating: number, count: 16) }
}
