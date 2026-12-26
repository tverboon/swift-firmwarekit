/// What `WiFiManager` needs from the Wi-Fi radio. Implement it to support another chip.
public protocol WiFiDriver: AnyObject {
  /// Starts the radio. The driver runs `onEvent` on the main task, and never inside a call
  /// to `connect(to:)` or `disconnect()`.
  func start(_ onEvent: @escaping (WiFiDriverEvent) -> Void)

  /// Starts one attempt. It ends with `.connected` or `.disconnected`, unless this throws.
  func connect(to network: WiFiNetwork) throws(WiFiDisconnectReason)

  /// Leaves the network or stops the attempt. `.disconnected` follows when that is done.
  func disconnect()
}
