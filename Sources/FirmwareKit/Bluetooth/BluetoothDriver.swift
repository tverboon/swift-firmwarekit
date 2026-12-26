/// What `BluetoothManager` needs from the Bluetooth radio. Implement it to support another chip.
///
/// When a connected device reads or writes a value, the driver calls `read` or `write` of the
/// characteristic itself, from any task. The device waits for the answer, so this does not go
/// through the main task.
public protocol BluetoothDriver: AnyObject {
  /// Starts the radio and offers the services. The driver runs `onEvent` on the main task.
  func start(
    name: String, services: [BluetoothService], _ onEvent: @escaping (BluetoothDriverEvent) -> Void)

  /// Broadcasts the name and these bytes until `.broadcastEnded`. Replaces the current broadcast.
  func broadcast(_ bytes: [UInt8], isConnectable: Bool) throws(BluetoothError)

  /// Sends the new value to the connected devices that want it.
  func sendUpdate(of characteristic: AnyCharacteristic)
}
