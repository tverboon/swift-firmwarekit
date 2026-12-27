/// The rules for names on a network.
enum NetworkName {
  /// Letters, digits and hyphens, but no hyphen at the start or the end.
  static func isValid(_ bytes: some Collection<UInt8>, maximumLength: Int) -> Bool {
    let hyphen = UInt8(ascii: "-")
    var last = hyphen
    for byte in bytes {
      switch byte {
      case UInt8(ascii: "a")...UInt8(ascii: "z"), UInt8(ascii: "A")...UInt8(ascii: "Z"),
        UInt8(ascii: "0")...UInt8(ascii: "9"), hyphen:
        last = byte
      default: return false
      }
    }
    return (1...maximumLength).contains(bytes.count) && bytes.first != hyphen && last != hyphen
  }
}
