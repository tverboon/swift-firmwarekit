import Testing

@testable import FirmwareKit

/// Mistakes that must stop the program with a clear message. Each runs in its own process.
struct BluetoothMistakeTests {
  @Test func aBroadcastThatIsTooLong() async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      WorkQueue.start(with: FakeTaskDriver())
      let bluetooth = BluetoothManager(driver: FakeBluetoothDriver(), name: "test")
      bluetooth.broadcast([UInt8](repeating: 1, count: 21))
    }
    #expect(result.output.contains("Bluetooth name and data do not fit in 31 bytes"))
  }

  @Test func aServiceWithAWrongID() async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      WorkQueue.start(with: FakeTaskDriver())
      let service = BluetoothService(id: [1, 2], characteristics: [])
      _ = BluetoothManager(driver: FakeBluetoothDriver(), name: "test", services: [service])
    }
    #expect(result.output.contains("a Bluetooth ID must have 16 bytes"))
  }

  @Test func aCharacteristicWithAWrongID() async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      WorkQueue.start(with: FakeTaskDriver())
      let light = AnyCharacteristic(Characteristic(id: [], value: true, isWritable: true))
      let service = BluetoothService(id: .id(0), characteristics: [light])
      _ = BluetoothManager(driver: FakeBluetoothDriver(), name: "test", services: [service])
    }
    #expect(result.output.contains("a Bluetooth ID must have 16 bytes"))
  }
}
