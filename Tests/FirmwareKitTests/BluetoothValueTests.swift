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
}
