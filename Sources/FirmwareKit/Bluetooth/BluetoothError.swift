/// Why a broadcast did not start.
public enum BluetoothError: Error, Equatable {
  /// The maximum number of devices is connected.
  case noFreeConnection
  /// The meaning of `code` depends on the driver.
  case other(code: Int)
}
