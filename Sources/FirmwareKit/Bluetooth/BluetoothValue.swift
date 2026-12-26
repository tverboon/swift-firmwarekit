/// A value that can be sent over Bluetooth.
public protocol BluetoothValue: Sendable {
  /// Returns `nil` if the bytes are not a valid value.
  init?(bytes: [UInt8])
  /// The value as it is sent over Bluetooth.
  var bytes: [UInt8] { get }
}

extension Bool: BluetoothValue {
  public init?(bytes: [UInt8]) {
    guard bytes.count == 1, bytes[0] <= 1 else { return nil }
    self = bytes[0] == 1
  }

  public var bytes: [UInt8] { [self ? 1 : 0] }
}

/// `nil` is sent as no bytes at all.
extension Optional: BluetoothValue where Wrapped: BluetoothValue {
  public init?(bytes: [UInt8]) {
    if bytes.isEmpty {
      self = .none
    } else if let value = Wrapped(bytes: bytes) {
      self = .some(value)
    } else {
      return nil
    }
  }

  public var bytes: [UInt8] { self?.bytes ?? [] }
}
