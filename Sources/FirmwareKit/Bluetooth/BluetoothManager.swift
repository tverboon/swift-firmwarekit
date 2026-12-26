/// Broadcasts a few bytes over Bluetooth Low Energy, and lets devices connect to use services.
///
/// Everyone nearby can read the broadcast and use the services, without pairing.
/// Create one manager, use it only on the main task, and end the program with `WorkQueue.main.runForever()`.
public final class BluetoothManager {
  private let driver: any BluetoothDriver
  private let name: String
  private let isConnectable: Bool
  private var payload: [UInt8] = []
  private var isReady = false
  /// The maximum number of devices is connected. Broadcasting is still possible.
  private var isFull = false

  /// Creates a manager with your own driver. The module for your chip can have a shorter `init`.
  public init(driver: any BluetoothDriver, name: String, services: [BluetoothService] = []) {
    self.driver = driver
    self.name = name
    self.isConnectable = !services.isEmpty

    for service in services {
      Self.checkID(service.id)
      for characteristic in service.characteristics {
        Self.checkID(characteristic.id)
        characteristic.notifier.value = {
          if self.isReady { driver.sendUpdate(of: characteristic) }
        }
      }
    }
    driver.start(name: name, services: services) { self.handle($0) }
  }

  /// Starts to broadcast these bytes, or replaces the current ones.
  ///
  /// They are sent as "manufacturer data", so they must start with a 2-byte company ID.
  public func broadcast(_ bytes: [UInt8]) {
    // The flags take 3 bytes. The name and the data both have 2 bytes in front of them.
    let size = 3 + (2 + name.utf8.count) + (2 + bytes.count)
    if size > 31 { fail("Bluetooth name and data do not fit in 31 bytes") }
    payload = bytes
    updateBroadcast()
  }

  private func handle(_ event: BluetoothDriverEvent) {
    switch event {
    case .ready:
      isReady = true
      isFull = false
    case .stopped:
      isReady = false
    case .broadcastEnded:
      break
    case .connectionEnded:
      isFull = false
    }
    updateBroadcast()
  }

  private func updateBroadcast() {
    guard isReady, !payload.isEmpty else { return }
    if isConnectable, !isFull, startBroadcast(isConnectable: true) { return }
    _ = startBroadcast(isConnectable: false)
  }

  /// After an unknown error, the next call to `broadcast` tries again.
  private func startBroadcast(isConnectable: Bool) -> Bool {
    do throws(BluetoothError) {
      try driver.broadcast(payload, isConnectable: isConnectable)
      return true
    } catch {
      if error == .noFreeConnection { isFull = true }
      return false
    }
  }

  private static func checkID(_ id: [UInt8]) {
    if id.count != 16 { fail("a Bluetooth ID must have 16 bytes") }
  }
}
