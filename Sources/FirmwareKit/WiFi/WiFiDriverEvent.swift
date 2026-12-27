/// What the radio reports to `WiFiManager`.
public enum WiFiDriverEvent: Sendable {
  /// The radio is ready.
  case ready
  /// The board is on the network and has an address.
  case connected(NetworkAddress)
  /// The attempt failed, the connection is lost, or `disconnect()` is done.
  case disconnected(WiFiDisconnectReason)
}
