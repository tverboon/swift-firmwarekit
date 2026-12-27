import FirmwareKit
import Testing

struct PackableTests {
  /// Checks the bytes, and that reading them gives the same value.
  private func check<Value: Packable & Equatable>(
    _ value: Value, is bytes: [UInt8], sourceLocation: SourceLocation = #_sourceLocation
  ) throws {
    var writer = ByteWriter()
    writer.write(value)
    #expect(writer.bytes == bytes, sourceLocation: sourceLocation)

    var reader = ByteReader(bytes)
    #expect(try reader.read(Value.self) == value, sourceLocation: sourceLocation)
    #expect(reader.isAtEnd, sourceLocation: sourceLocation)
  }

  private func error<Value: Packable>(reading type: Value.Type, from bytes: [UInt8]) -> UnpackError? {
    var reader = ByteReader(bytes)
    do throws(UnpackError) {
      _ = try reader.read(type)
      return nil
    } catch {
      return error
    }
  }

  @Test func integersStartWithTheLowestByte() throws {
    try check(UInt8(0xAB), is: [0xAB])
    try check(UInt16(0x1234), is: [0x34, 0x12])
    try check(UInt32(0x1234_5678), is: [0x78, 0x56, 0x34, 0x12])
    try check(UInt64(0x0102_0304_0506_0708), is: [8, 7, 6, 5, 4, 3, 2, 1])
    try check(UInt64.max, is: [UInt8](repeating: 0xFF, count: 8))
  }

  @Test func integersCanBeNegative() throws {
    try check(Int8(-1), is: [0xFF])
    try check(Int16(-2), is: [0xFE, 0xFF])
    try check(Int32.min, is: [0, 0, 0, 0x80])
    try check(Int64.min, is: [0, 0, 0, 0, 0, 0, 0, 0x80])
    try check(Int64.max, is: [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x7F])
  }

  @Test func decimalNumbersAreNotRounded() throws {
    try check(Float(21.5), is: [0, 0, 0xAC, 0x41])
    try check(Float.infinity, is: [0, 0, 0x80, 0x7F])
    try check(Double(-2), is: [0, 0, 0, 0, 0, 0, 0, 0xC0])

    var writer = ByteWriter()
    writer.write(Float.nan)
    var reader = ByteReader(writer.bytes)
    #expect(try reader.read(Float.self).isNaN)
  }

  @Test func aBoolIsZeroOrOne() throws {
    try check(false, is: [0])
    try check(true, is: [1])
    #expect(error(reading: Bool.self, from: [2]) == .invalidValue)
  }

  @Test func textHasItsLengthInFront() throws {
    try check("", is: [0, 0])
    try check("Lamp", is: [4, 0, 0x4C, 0x61, 0x6D, 0x70])
    try check("é🌡", is: [6, 0, 0xC3, 0xA9, 0xF0, 0x9F, 0x8C, 0xA1])
    // The character that Swift uses for wrong bytes is valid by itself.
    try check("\u{FFFD}", is: [3, 0, 0xEF, 0xBF, 0xBD])
  }

  @Test(arguments: [[0xFF], [0xC3], [0x41, 0x80], [0xED, 0xA0, 0x80]] as [[UInt8]])
  func textMustBeValid(bytes: [UInt8]) {
    #expect(error(reading: String.self, from: [UInt8(bytes.count), 0] + bytes) == .invalidValue)
  }

  @Test func aListHasItsLengthInFront() throws {
    try check([UInt16](), is: [0, 0])
    try check([1, 2, 3] as [UInt16], is: [3, 0, 1, 0, 2, 0, 3, 0])
    try check([[true], [], [false, true]], is: [3, 0, 1, 0, 1, 0, 0, 2, 0, 0, 1])
  }

  @Test func theLongestListAndTextFit() throws {
    let bytes = [UInt8](repeating: 0x41, count: 65535)
    try check(bytes, is: [0xFF, 0xFF] + bytes)
    try check(String(decoding: bytes, as: UTF8.self), is: [0xFF, 0xFF] + bytes)
  }

  @Test func anOptionalStartsWithAByte() throws {
    try check(nil as UInt16?, is: [0])
    try check(5 as UInt16?, is: [1, 5, 0])
    try check(.some(nil) as Bool??, is: [1, 0])
    #expect(error(reading: UInt16?.self, from: [2, 5, 0]) == .invalidValue)
  }

  @Test func anEnumWithRawValuesNeedsNoCode() throws {
    try check(TestMessage.Color.green, is: [2])
    #expect(error(reading: TestMessage.Color.self, from: [3]) == .unknownCase)
  }

  @Test func aMessageStartsWithTheNumberOfItsCase() throws {
    let reading = TestMessage.Reading(temperature: 21.5, uptime: 3600)
    let bytes: [UInt8] = [0, 0, 0xAC, 0x41, 0x10, 0x0E, 0, 0]
    try check(TestMessage.reading(reading), is: [1] + bytes)
    try check(TestMessage.setLight(true), is: [2, 1])
    try check(TestMessage.setName("Lamp", color: .red), is: [3, 4, 0, 0x4C, 0x61, 0x6D, 0x70, 1, 1])
    try check(TestMessage.history([reading, reading]), is: [4, 2, 0] + bytes + bytes)
    #expect(error(reading: TestMessage.self, from: [5, 1]) == .unknownCase)
  }
}
