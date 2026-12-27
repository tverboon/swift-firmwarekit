/// Shows that a device is still there, even if it has nothing to say.
///
/// A `MessageServer` and a `MessageClient` send heartbeats by themselves. So you need this only if you
/// connect to one of them with other code, for example in an app:
///
/// - Send `bytes` at least every `interval`. Otherwise the other side closes the connection.
/// - Close the connection if nothing arrives for `timeout`, not even a heartbeat. The other side has
///   no power or no network then, and TCP itself can need minutes to notice that.
///
/// A `MessageReader` skips heartbeats, so you never get one as a message.
public enum Heartbeat {
  /// An empty message: only a length of 0.
  public static let bytes: [UInt8] = [0, 0]
  /// In seconds.
  public static let interval = 10
  /// In seconds. It is longer than two intervals, so one late heartbeat is no problem.
  public static let timeout = 25
}
