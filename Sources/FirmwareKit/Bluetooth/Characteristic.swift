/// A value that connected devices can read. They hear about each change, and can change it
/// themselves if you allow that.
public final class Characteristic<Value: BluetoothValue>: Sendable {
  /// The Bluetooth ID, which must have 16 bytes.
  public let id: [UInt8]
  /// Whether connected devices can change the value. Everyone nearby can connect.
  public let isWritable: Bool
  /// The driver's task and the main task both use this.
  private let stored: Protected<Value>
  private let handler = MainOnly<((Value) -> Void)?>(nil)
  let notifier = MainOnly<(() -> Void)?>(nil)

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

  /// Sets the closure that runs on the main task when a connected device has sent a new value. It does
  /// not run when you change `value` yourself.
  public func onReceive(_ handler: @escaping (Value) -> Void) {
    self.handler.value = handler
  }

  /// Runs on the driver's task. Returns `false` if the bytes are not a valid value.
  func receive(_ bytes: [UInt8]) -> Bool {
    guard let newValue = Value(bytes: bytes) else { return false }
    value = newValue
    WorkQueue.main.async { self.handler.value?(newValue) }
    return true
  }
}
