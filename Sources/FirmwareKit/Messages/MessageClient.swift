/// Exchanges messages with a `MessageServer` over TCP, and keeps the connection open.
///
/// ```swift
/// let client = MessageClient<Message>(host: "192.168.1.20", port: 4000)
/// client.onReceive { message in handle(message) }
/// client.onConnect { client.send(.setLight(true)) }
/// client.connect()
/// ```
///
/// It never gives up: after a failure it waits 1, 2, 4... up to 30 seconds and tries again. It also
/// does that if it hears nothing from the server for 25 seconds, not even a `Heartbeat`.
///
/// Create one client for each server, and keep using it: closures that use the client itself keep it
/// in memory. Use it only on the main task.
public final class MessageClient<Message: Packable> {
  private let client: TCPClient
  private let maximumMessageSize: Int
  private var messageHandler: ((Message) -> Void)?
  private var connectHandler: (() -> Void)?
  private var disconnectHandler: ((TCPError, Int) -> Void)?
  private var connection: MessageConnection<Message>?

  /// Creates a client with your own driver. The module for your chip can have a shorter `init`.
  ///
  /// `host` is a name, or an address such as "192.168.1.20". `maximumMessageSize` is in bytes, and
  /// must be the same for the server.
  public init(driver: any TCPDriver, host: String, port: UInt16, maximumMessageSize: Int = 1024) {
    client = TCPClient(driver: driver, host: host, port: port)
    self.maximumMessageSize = maximumMessageSize
  }

  public var isConnected: Bool { connection?.isOpen ?? false }

  /// Sets the closure that gets each message from the server.
  public func onReceive(_ handler: @escaping (Message) -> Void) {
    messageHandler = handler
  }

  /// Sets the closure that runs each time when the client has connected.
  public func onConnect(_ handler: @escaping () -> Void) {
    connectHandler = handler
  }

  /// Sets the closure that runs when an attempt has failed or the connection is closed. It also
  /// gets the number of seconds until the next attempt. It does not run after `disconnect()`.
  public func onDisconnect(_ handler: @escaping (_ error: TCPError, _ retryIn: Int) -> Void) {
    disconnectHandler = handler
  }

  /// Sends a message, without waiting for the server.
  ///
  /// Returns `false` if the message will not be sent. Then there is no connection, the server is too
  /// slow, or the message is longer than the maximum.
  @discardableResult
  public func send(_ message: Message) -> Bool {
    connection?.send(message) ?? false
  }

  /// Connects, and connects again each time the connection is closed.
  ///
  /// If it is waiting for the next attempt, it tries immediately. So call this when the network is
  /// back.
  public func connect() {
    client.onConnect { self.didConnect($0) }
    client.onDisconnect { error, retryIn in
      self.connection = nil
      self.disconnectHandler?(error, retryIn)
    }
    client.connect()
  }

  /// Closes the connection, and stays offline until you call `connect()`.
  public func disconnect() {
    client.disconnect()
    connection = nil
    // These closures use this client, so without this it never leaves the memory.
    client.onConnect { _ in }
    client.onDisconnect { _, _ in }
  }

  private func didConnect(_ connection: TCPConnection) {
    self.connection = MessageConnection(
      connection, maximumSize: maximumMessageSize,
      onReceive: { message, _ in self.messageHandler?(message) },
      onClose: { _, _ in })
    connectHandler?()
  }
}
