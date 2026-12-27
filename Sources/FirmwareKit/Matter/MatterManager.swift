/// Offers accessories to Apple Home, and to other apps that support Matter.
///
/// ```swift
/// let light = MatterLight()
/// let sensor = MatterTemperatureSensor()
/// let matter = MatterManager(accessories: [light, sensor])
/// print("Pairing code: \(matter.pairingCode)")
///
/// light.onReceive { isOn in led.set(on: isOn) }
/// sensor.celsius = 21.5
/// ```
///
/// Matter connects to the network by itself. The app gives it the name and password while pairing, so
/// do not use a `WiFiManager` too.
///
/// Create one manager, use it only on the main task, and end the program with `WorkQueue.main.runForever()`.
public final class MatterManager {
  private let driver: any MatterDriver
  private let accessories: [MatterAccessory]
  private var handler: ((MatterEvent) -> Void)?
  private var isConnected = false
  /// The board starts again after this, so it never becomes `false`.
  private var isUnpairing = false

  /// The digits that someone types in an app to add the board to their home.
  public var pairingCode: String { driver.pairingCode }

  /// Creates a manager with your own driver. The module for your chip can have a shorter `init`.
  ///
  /// Homes remember an accessory by its place in the list. So add new accessories at the end. After any
  /// other change of the list, call `unpair()` once, and pair the board again.
  public init(driver: any MatterDriver, accessories: [MatterAccessory]) {
    if accessories.isEmpty { fail("Matter needs at least one accessory") }
    self.driver = driver
    self.accessories = accessories

    for (place, accessory) in accessories.enumerated() {
      if accessory.sender != nil { fail("a Matter accessory can only be in the list once") }
      accessory.sender = { driver.send($0, from: place) }
    }
    let savedValues = driver.start(accessories: accessories.map { $0.type }) { self.handle($0) }
    for (accessory, savedValue) in zip(accessories, savedValues) { accessory.didStart(with: savedValue) }
  }

  /// Sets the closure that runs with all events, on the main task. Replaces the previous one.
  public func onEvent(_ handler: @escaping (MatterEvent) -> Void) {
    self.handler = handler
  }

  /// Ends the pairing with every home, and erases the name and password of the network. Then the board
  /// starts again, ready to pair.
  ///
  /// Use it for example when someone holds a button for 10 seconds, because they lost the phone that
  /// paired the board. An app can keep showing the board until someone removes it there too.
  public func unpair() {
    if isUnpairing { return }
    isUnpairing = true
    driver.unpair()
  }

  private func handle(_ event: MatterDriverEvent) {
    switch event {
    case .received(let value, let place):
      accessories[place].receive(value)
    case .identify(let isActive, let place):
      accessories[place].identify(isActive)
    case .event(.connected):
      // A network can have more than one address, but that is not a new connection.
      if isConnected { return }
      isConnected = true
      handler?(.connected)
    case .event(.disconnected):
      if !isConnected { return }
      isConnected = false
      handler?(.disconnected)
    case .event(.removed):
      // While unpairing, the homes are removed by the board itself.
      if isUnpairing { return }
      handler?(.removed)
      unpair()
    case .event(let event):
      handler?(event)
    }
  }
}
