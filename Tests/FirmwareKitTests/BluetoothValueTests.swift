import Testing

@testable import FirmwareKit

struct BluetoothValueTests {
  @Test(arguments: [true, false])
  func boolSurvivesARoundTrip(value: Bool) {
    #expect(Bool(bytes: value.bytes) == value)
  }

  @Test(arguments: [[], [2], [255], [0, 1]] as [[UInt8]])
  func boolRefusesOtherBytes(bytes: [UInt8]) {
    #expect(Bool(bytes: bytes) == nil)
  }

  @Test func aPackableTypeNeedsNoCode() {
    let message = TestMessage.setName("Lamp", color: .green)
    var writer = ByteWriter()
    writer.write(message)
    #expect(message.bytes == writer.bytes)
    #expect(TestMessage(bytes: message.bytes) == message)

    #expect(TestMessage(bytes: []) == nil)
    #expect(TestMessage(bytes: message.bytes.dropLast()) == nil)
    #expect(TestMessage(bytes: message.bytes + [0]) == nil)
  }

  /// Unlike in a message, where `nil` is one byte.
  @Test func nilHasNoBytesOverBluetooth() {
    typealias Value = Optional<TestMessage>
    #expect(Value.none.bytes == [])
    #expect(Value.some(.setLight(true)).bytes == [2, 1])
    #expect(Value(bytes: []) == .some(.none))
    #expect(Value(bytes: [2, 1]) == .some(.setLight(true)))
    #expect(Value(bytes: [0]) == nil)
  }
}

extension TestMessage {
  fileprivate init?(bytes: ArraySlice<UInt8>) { self.init(bytes: Array(bytes)) }
}
