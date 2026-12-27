import Testing

@testable import FirmwareKit

extension WorkQueueTests {
  struct MatterTests {
    private typealias Message = FakeMatterDriver.Message

    private let tasks = FakeTaskDriver()
    private let light = MatterLight()
    private let sensor = MatterTemperatureSensor()

    init() {
      WorkQueue.restart(with: tasks)
    }

    @Test func theAccessoriesKeepTheirOrder() {
      let driver = FakeMatterDriver()
      let matter = MatterManager(driver: driver, accessories: [sensor, light])
      #expect(driver.accessories == [.temperatureSensor, .light])
      #expect(matter.pairingCode == "12345678901")
    }

    // MARK: - Light

    @Test func aHomeSwitchesTheLight() {
      let driver = FakeMatterDriver()
      _ = MatterManager(driver: driver, accessories: [light])
      tasks.run(milliseconds: 1)
      var received: [Bool] = []
      light.onReceive { received.append($0) }

      driver.report(.received(.isOn(true), accessory: 0))
      #expect(light.isOn)
      driver.report(.received(.isOn(false), accessory: 0))
      #expect(!light.isOn)
      #expect(received == [true, false])
      #expect(driver.sent.isEmpty, "the homes know this already")
    }

    @Test func theProgramSwitchesTheLight() {
      let driver = FakeMatterDriver()
      _ = MatterManager(driver: driver, accessories: [light])
      tasks.run(milliseconds: 1)
      light.onReceive { _ in Issue.record("this did not come from a home") }

      light.isOn = true
      light.isOn = true
      light.isOn = false
      #expect(
        driver.sent == [
          Message(value: .isOn(true), accessory: 0),
          Message(value: .isOn(false), accessory: 0),
        ])
    }

    @Test(arguments: [true, false]) func theLightStartsWithTheSavedState(isOn: Bool) {
      let driver = FakeMatterDriver(savedLights: [0: isOn])
      _ = MatterManager(driver: driver, accessories: [light])
      #expect(light.isOn == isOn)
      var received: [Bool] = []
      light.onReceive { received.append($0) }
      tasks.run(milliseconds: 1)
      #expect(received == [isOn])
      #expect(driver.sent.isEmpty)
    }

    @Test func theSavedStateArrivesOnceIfTheClosureWasSetFirst() {
      var received: [Bool] = []
      light.onReceive { received.append($0) }
      _ = MatterManager(driver: FakeMatterDriver(savedLights: [0: true]), accessories: [light])
      tasks.run(milliseconds: 1)
      #expect(received == [true])
    }

    @Test func aChangeDirectlyAfterTheStartWins() {
      let driver = FakeMatterDriver(savedLights: [0: false])
      _ = MatterManager(driver: driver, accessories: [light])
      var received: [Bool] = []
      light.onReceive { received.append($0) }
      light.isOn = true
      tasks.run(milliseconds: 1)
      #expect(received == [true])
      #expect(driver.sent == [Message(value: .isOn(true), accessory: 0)])
    }

    @Test func theSavedStateReplacesAnEarlierChange() {
      light.isOn = true
      let driver = FakeMatterDriver(savedLights: [0: false])
      _ = MatterManager(driver: driver, accessories: [light])
      #expect(!light.isOn)
      #expect(driver.sent.isEmpty)
    }

    @Test func eachLightHasItsOwnState() {
      let other = MatterLight()
      let driver = FakeMatterDriver(savedLights: [2: true])
      _ = MatterManager(driver: driver, accessories: [light, sensor, other])
      #expect(!light.isOn)
      #expect(other.isOn)
      driver.report(.received(.isOn(true), accessory: 0))
      other.isOn = false
      #expect(light.isOn)
      #expect(driver.sent == [Message(value: .isOn(false), accessory: 2)])
    }

    // MARK: - Temperature

    @Test func theTemperatureIsSentInHundredths() {
      let driver = FakeMatterDriver()
      _ = MatterManager(driver: driver, accessories: [light, sensor])
      sensor.celsius = 21.5
      sensor.celsius = -0.126
      #expect(
        driver.sent == [
          Message(value: .temperature(hundredths: 2150), accessory: 1),
          Message(value: .temperature(hundredths: -13), accessory: 1),
        ])
    }

    @Test func onlyARealChangeIsSent() {
      let driver = FakeMatterDriver()
      _ = MatterManager(driver: driver, accessories: [sensor])
      sensor.celsius = nil
      sensor.celsius = 20
      sensor.celsius = 20.001
      sensor.celsius = nil
      #expect(
        driver.sent == [
          Message(value: .temperature(hundredths: 2000), accessory: 0),
          Message(value: .temperature(hundredths: nil), accessory: 0),
        ])
    }

    @Test func aTemperatureFromBeforeTheStartIsSent() {
      sensor.celsius = 20
      let driver = FakeMatterDriver()
      _ = MatterManager(driver: driver, accessories: [sensor])
      #expect(driver.sent == [Message(value: .temperature(hundredths: 2000), accessory: 0)])
    }

    @Test(arguments: [(-273.15, -27315), (327.67, 32767)] as [(Float, Int16)])
    func extremeTemperaturesArePossible(celsius: Float, hundredths: Int16) {
      let driver = FakeMatterDriver()
      _ = MatterManager(driver: driver, accessories: [sensor])
      sensor.celsius = celsius
      #expect(driver.sent == [Message(value: .temperature(hundredths: hundredths), accessory: 0)])
    }

    @Test(arguments: [-273.2, 327.7, .nan, .infinity, -.infinity, .greatestFiniteMagnitude] as [Float])
    func impossibleTemperaturesAreUnknown(celsius: Float) {
      let driver = FakeMatterDriver()
      _ = MatterManager(driver: driver, accessories: [sensor])
      sensor.celsius = 20
      sensor.celsius = celsius
      #expect(driver.sent.last == Message(value: .temperature(hundredths: nil), accessory: 0))
    }

    // MARK: - Unpairing

    @Test func theProgramUnpairsTheBoardOnce() {
      let driver = FakeMatterDriver()
      let matter = MatterManager(driver: driver, accessories: [light])
      matter.onEvent { _ in Issue.record("the program knows this already") }
      #expect(driver.unpairCount == 0)
      matter.unpair()
      matter.unpair()
      driver.report(.event(.removed))
      #expect(driver.unpairCount == 1)
    }

    @Test func theBoardUnpairsItselfAfterTheLastHome() {
      let driver = FakeMatterDriver()
      let matter = MatterManager(driver: driver, accessories: [light])
      var unpairCounts: [Int] = []
      matter.onEvent { event in
        #expect(event == .removed)
        unpairCounts.append(driver.unpairCount)
      }
      driver.report(.event(.removed))
      driver.report(.event(.removed))
      #expect(unpairCounts == [0], "the program hears it once, and before the board starts again")
      #expect(driver.unpairCount == 1)
    }

    // MARK: - Events

    @Test func onlyTheRightAccessoryIdentifiesItself() {
      let driver = FakeMatterDriver()
      _ = MatterManager(driver: driver, accessories: [light, sensor])
      var events: [Bool] = []
      sensor.onIdentify { events.append($0) }
      light.onIdentify { _ in Issue.record("this is the wrong accessory") }
      driver.report(.identify(isActive: true, accessory: 1))
      driver.report(.identify(isActive: false, accessory: 1))
      #expect(events == [true, false])
    }

    @Test func aSecondAddressIsNotANewConnection() {
      let driver = FakeMatterDriver()
      let matter = MatterManager(driver: driver, accessories: [light])
      var events: [String] = []
      matter.onEvent { events.append($0.description) }
      driver.report(.event(.disconnected))
      driver.report(.event(.connected))
      driver.report(.event(.connected))
      driver.report(.event(.disconnected))
      driver.report(.event(.connected))
      #expect(events == ["Matter: connected", "Matter: disconnected", "Matter: connected"])
    }

    @Test func theProgramSeesEveryStepOfPairing() {
      let driver = FakeMatterDriver()
      let matter = MatterManager(driver: driver, accessories: [light])
      var events: [String] = []
      matter.onEvent { events.append($0.description) }
      for event in [MatterEvent.readyToPair, .pairing, .pairingFailed, .pairing, .paired, .paired, .removed] {
        driver.report(.event(event))
      }
      #expect(
        events == [
          "Matter: ready to pair", "Matter: pairing", "Matter: pairing failed", "Matter: pairing",
          "Matter: paired", "Matter: paired", "Matter: removed from the last home",
        ])
    }
  }
}
