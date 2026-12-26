/// A group of values that connected devices can use.
public struct BluetoothService {
  /// The Bluetooth ID, which must have 16 bytes.
  public let id: [UInt8]
  public let characteristics: [AnyCharacteristic]

  public init(id: [UInt8], characteristics: [AnyCharacteristic]) {
    self.id = id
    self.characteristics = characteristics
  }
}
