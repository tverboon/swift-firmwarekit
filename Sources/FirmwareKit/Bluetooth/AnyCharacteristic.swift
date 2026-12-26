/// A characteristic without the type of its value, so that a service can have different types.
public final class AnyCharacteristic: Sendable {
  public let id: [UInt8]
  public let isWritable: Bool
  /// Tells the connected devices that there is a new value. `BluetoothManager` fills it in.
  let notifier: MainOnly<(() -> Void)?>
  /// Returns the current value as bytes. Can be used from any task.
  public let read: @Sendable () -> [UInt8]
  /// Changes the value. Returns `false` if the bytes are not a valid value. Can be used from any
  /// task.
  public let write: @Sendable ([UInt8]) -> Bool

  public init<Value>(_ characteristic: Characteristic<Value>) {
    id = characteristic.id
    isWritable = characteristic.isWritable
    notifier = characteristic.notifier
    read = { characteristic.value.bytes }
    write = { characteristic.receive($0) }
  }
}
