import Testing

@testable import FirmwareKit

/// Matter without a network. It saves the lights, and the test decides what a home does.
final class FakeMatterDriver: MatterDriver {
  struct Message: Equatable {
    let value: MatterValue
    let accessory: Int
  }

  let pairingCode = "12345678901"
  private(set) var accessories: [MatterAccessoryType] = []
  /// Everything that the homes heard, in order.
  private(set) var sent: [Message] = []
  private(set) var unpairCount = 0
  /// What Matter saved before the start: for each place in the list, whether that light is on.
  private let savedLights: [Int: Bool]
  private var onEvent: ((MatterDriverEvent) -> Void)?

  init(savedLights: [Int: Bool] = [:]) {
    self.savedLights = savedLights
  }

  func start(accessories: [MatterAccessoryType], _ onEvent: @escaping (MatterDriverEvent) -> Void)
    -> [MatterValue?]
  {
    #expect(self.onEvent == nil, "Matter can only start once")
    self.accessories = accessories
    self.onEvent = onEvent
    return accessories.enumerated().map { place, type in
      type == .light ? .isOn(savedLights[place] ?? false) : nil
    }
  }

  func send(_ value: MatterValue, from accessory: Int) {
    #expect(onEvent != nil, "Matter has not started")
    sent.append(Message(value: value, accessory: accessory))
  }

  func unpair() {
    unpairCount += 1
  }

  /// What a home or the network does.
  func report(_ event: MatterDriverEvent) {
    onEvent?(event)
  }
}
