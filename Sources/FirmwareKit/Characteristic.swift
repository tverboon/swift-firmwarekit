/// A value that connected devices can read. They hear about each change, and can change it
/// themselves if you allow that.
public final class Characteristic<Value: BluetoothValue>: Sendable {
  public let id: [UInt8]
  public let isWritable: Bool
  /// The driver's task and the main task both use this.
  private let stored: Protected<Value>
  private let handler = MainOnly<((Value) -> Void)?>(nil)
  fileprivate let notifier = MainOnly<(() -> Void)?>(nil)

  public init(id: [UInt8], value: Value, isWritable: Bool) {
    self.id = id
    self.isWritable = isWritable
    self.stored = Protected(value)
  }

  /// Can be used from any task.
  public var value: Value {
    get { stored.withLock { $0 } }
    set {
      stored.withLock { $0 = newValue }
      WorkQueue.main.async { self.notifier.value?() }
    }
  }

  /// Sets the closure that runs on the main task after a connected device changed the value.
  public func onWrite(_ handler: @escaping (Value) -> Void) {
    self.handler.value = handler
  }

  /// Runs on the driver's task. Returns `false` if the bytes are not a valid value.
  fileprivate func receive(_ bytes: [UInt8]) -> Bool {
    guard let newValue = Value(bytes: bytes) else { return false }
    value = newValue
    WorkQueue.main.async { self.handler.value?(newValue) }
    return true
  }
}

/// A characteristic without the type of its value, so that a service can have different types.
public final class AnyCharacteristic: Sendable {
  public let id: [UInt8]
  public let isWritable: Bool
  /// Tells the connected devices that there is a new value. `BluetoothManager` fills it in.
  let notifier: MainOnly<(() -> Void)?>
  public let read: @Sendable () -> [UInt8]
  /// Returns `false` if the bytes are not a valid value.
  public let write: @Sendable ([UInt8]) -> Bool

  public init<Value>(_ characteristic: Characteristic<Value>) {
    id = characteristic.id
    isWritable = characteristic.isWritable
    notifier = characteristic.notifier
    read = { characteristic.value.bytes }
    write = { characteristic.receive($0) }
  }
}

/// A group of values that connected devices can use.
public struct BluetoothService {
  public let id: [UInt8]
  public let characteristics: [AnyCharacteristic]

  public init(id: [UInt8], characteristics: [AnyCharacteristic]) {
    self.id = id
    self.characteristics = characteristics
  }
}
