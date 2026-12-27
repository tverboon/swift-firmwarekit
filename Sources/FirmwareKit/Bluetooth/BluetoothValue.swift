/// A value that can be sent over Bluetooth.
///
/// A `Packable` type needs no more code for this: `struct Measurement: Packable, BluetoothValue`.
public protocol BluetoothValue: Sendable {
  /// Returns `nil` if the bytes are not a valid value.
  init?(bytes: [UInt8])
  /// The value as it is sent over Bluetooth.
  var bytes: [UInt8] { get }
}

/// Sends the same bytes as `ByteWriter`. All received bytes must belong to the value.
extension BluetoothValue where Self: Packable {
  public init?(bytes: [UInt8]) {
    var reader = ByteReader(bytes)
    guard let value = try? reader.read(Self.self), reader.isAtEnd else { return nil }
    self = value
  }

  public var bytes: [UInt8] {
    var writer = ByteWriter()
    writer.write(self)
    return writer.bytes
  }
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
