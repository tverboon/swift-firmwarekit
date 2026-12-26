import Testing

@testable import FirmwareKit

extension WorkQueueTests {
  struct BluetoothTests {
    private typealias Broadcast = FakeBluetoothDriver.Broadcast

    private let tasks = FakeTaskDriver()
    private let radio = FakeBluetoothDriver()
    private let light: Characteristic<Bool>
    private let services: [BluetoothService]

    init() {
      WorkQueue.restart(with: tasks)
      light = Characteristic(id: .id(1), value: false, isWritable: true)
      services = [BluetoothService(id: .id(0), characteristics: [AnyCharacteristic(light)])]
    }

    // MARK: - Broadcast

    @Test func theBroadcastStartsWhenTheRadioIsReady() {
      let bluetooth = BluetoothManager(driver: radio, name: "test", services: services)
      bluetooth.broadcast([1])
      #expect(radio.broadcast == nil)
      radio.becomeReady()
      #expect(radio.broadcast == Broadcast(bytes: [1], isConnectable: true))
      bluetooth.broadcast([2])
      #expect(radio.broadcast == Broadcast(bytes: [2], isConnectable: true))
    }

    @Test func nothingIsBroadcastWithoutBytes() {
      _ = BluetoothManager(driver: radio, name: "test", services: services)
      radio.becomeReady()
      #expect(radio.broadcast == nil)
    }

    @Test func devicesCannotConnectWithoutServices() {
      let bluetooth = BluetoothManager(driver: radio, name: "test")
      radio.becomeReady()
      bluetooth.broadcast([1])
      #expect(radio.broadcast == Broadcast(bytes: [1], isConnectable: false))
    }

    @Test func theBroadcastContinuesAfterAConnection() {
      let bluetooth = BluetoothManager(driver: radio, name: "test", services: services)
      radio.becomeReady()
      bluetooth.broadcast([1])
      radio.connectDevice()
      #expect(radio.broadcast == Broadcast(bytes: [1], isConnectable: true))
    }

    @Test func aNewDeviceCanConnectWhenAnotherOneLeaves() {
      let bluetooth = BluetoothManager(driver: radio, name: "test", services: services)
      radio.becomeReady()
      bluetooth.broadcast([1])
      for _ in 1...3 { radio.connectDevice() }
      #expect(radio.broadcast == Broadcast(bytes: [1], isConnectable: false))
      bluetooth.broadcast([2])
      #expect(radio.broadcast == Broadcast(bytes: [2], isConnectable: false))
      #expect(radio.refusals == 1, "trying again interrupts the broadcast")
      radio.disconnectDevice()
      #expect(radio.broadcast == Broadcast(bytes: [2], isConnectable: true))
    }

    @Test func theBroadcastContinuesAfterAnErrorOfTheRadio() {
      let bluetooth = BluetoothManager(driver: radio, name: "test", services: services)
      radio.becomeReady()
      bluetooth.broadcast([1])
      for _ in 1...3 { radio.connectDevice() }
      radio.stopWithError()
      bluetooth.broadcast([2])
      #expect(radio.broadcast == nil)
      radio.becomeReady()
      #expect(radio.broadcast == Broadcast(bytes: [2], isConnectable: true))
    }

    @Test func anUnknownErrorIsTemporary() {
      let bluetooth = BluetoothManager(driver: radio, name: "test", services: services)
      radio.becomeReady()
      radio.nextError = .other(code: 1)
      bluetooth.broadcast([1])
      #expect(radio.broadcast == Broadcast(bytes: [1], isConnectable: false))
      bluetooth.broadcast([2])
      #expect(radio.broadcast == Broadcast(bytes: [2], isConnectable: true))
    }

    @Test func aFullBroadcastFits() {
      let bluetooth = BluetoothManager(driver: radio, name: "test")
      radio.becomeReady()
      bluetooth.broadcast([UInt8](repeating: 1, count: 20))
      #expect(radio.broadcast?.bytes.count == 20)
    }

    // MARK: - Characteristics

    @Test func devicesHearAboutANewValueOnce() {
      _ = BluetoothManager(driver: radio, name: "test", services: services)
      light.value = true  // Nobody can be connected yet.
      tasks.run(milliseconds: 1)
      #expect(radio.updates.isEmpty)
      radio.becomeReady()
      light.value = false
      #expect(!light.value)
      tasks.run(milliseconds: 1)
      #expect(radio.updates == [.id(1)])
    }

    @Test func aDeviceCanChangeAValue() {
      _ = BluetoothManager(driver: radio, name: "test", services: services)
      radio.becomeReady()
      let bluetooth = services[0].characteristics[0]
      var received: Bool?
      light.onWrite {
        #expect(WorkQueue.main.isCurrent)
        received = $0
      }
      WorkQueue.background.async { bluetooth.write([1]) } then: { #expect($0) }
      tasks.run(milliseconds: 1)
      #expect(received == true)
      #expect(light.value)
      #expect(bluetooth.read() == [1])
      #expect(radio.updates == [.id(1)], "the other devices must hear about it")
    }

    @Test func aWrongValueIsRefused() {
      _ = BluetoothManager(driver: radio, name: "test", services: services)
      radio.becomeReady()
      light.onWrite { _ in Issue.record("the closure got the value") }
      #expect(!services[0].characteristics[0].write([2]))
      tasks.run(milliseconds: 1)
      #expect(!light.value)
      #expect(radio.updates.isEmpty)
    }
  }
}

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

extension [UInt8] {
  /// A Bluetooth ID for the tests.
  static func id(_ number: UInt8) -> [UInt8] { [UInt8](repeating: number, count: 16) }
}
