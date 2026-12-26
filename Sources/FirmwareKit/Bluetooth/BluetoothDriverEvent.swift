/// What the radio reports to `BluetoothManager`.
public enum BluetoothDriverEvent: Sendable {
  /// The radio is ready. This comes again if it has restarted by itself after an error.
  case ready
  /// The radio has an error. All connections are lost, and `.ready` follows.
  case stopped
  /// For example because a device has connected.
  case broadcastEnded
  /// A device has left.
  case connectionEnded
}
