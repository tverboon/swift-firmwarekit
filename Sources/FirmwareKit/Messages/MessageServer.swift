/// Exchanges messages with other devices that connect to it over TCP.
///
/// ```swift
/// let server = MessageServer<Message>(port: 4000)
/// server.onMessage { message, connection in
///   if case .setLight(let isOn) = message { led.set(on: isOn) }
/// }
/// server.send(.measurement(measurement))  // To all connected devices.
/// ```
///
/// The devices use a `MessageClient` with the same type of messages. You can create the server before
/// the network is ready. Everyone on the network can connect, without a password. Use it only on the
/// main task.
///
/// A device that sends an invalid message is disconnected, and so is a device that sends nothing for
/// 25 seconds. A `MessageClient` therefore sends an empty message every 10 seconds. Other programs
/// must do that too: it is a length of 0, so 2 bytes.
public final class MessageServer<Message: Packable> {
  private let listener: TCPListener
  private let maximumMessageSize: Int
  private var messageHandler: ((Message, MessageConnection<Message>) -> Void)?
  private var connectHandler: ((MessageConnection<Message>) -> Void)?
  private var disconnectHandler: ((MessageConnection<Message>, TCPError) -> Void)?
  private var allConnections: [MessageConnection<Message>] = []

  /// Creates a server with your own driver. The module for your chip can have a shorter `init`.
  ///
  /// More devices than `maximumConnections` are refused. `maximumMessageSize` is in bytes, and must
  /// be the same for the clients.
  public init(
    driver: any TCPDriver, port: UInt16, maximumConnections: Int = 4, maximumMessageSize: Int = 1024
  ) {
    self.maximumMessageSize = maximumMessageSize
    listener = TCPListener(driver: driver, port: port, maximumConnections: maximumConnections)
    listener.onConnect { self.add($0) }
  }

  /// All devices that are connected now.
  public var connections: [MessageConnection<Message>] { allConnections.filter { $0.isOpen } }

  /// Sets the closure that gets each message, and the connection of its sender.
  public func onMessage(_ handler: @escaping (Message, MessageConnection<Message>) -> Void) {
    messageHandler = handler
  }

  /// Sets the closure that runs when a device has connected.
  public func onConnect(_ handler: @escaping (MessageConnection<Message>) -> Void) {
    connectHandler = handler
  }

  /// Sets the closure that runs after a connection is closed, also if you did that yourself.
  public func onDisconnect(_ handler: @escaping (MessageConnection<Message>, TCPError) -> Void) {
    disconnectHandler = handler
  }

  /// Sends a message to all connected devices. A device that is too slow misses it.
  ///
  /// Returns `false` if the message is longer than the maximum. Then nobody gets it.
  @discardableResult
  public func send(_ message: Message) -> Bool {
    guard let bytes = MessageConnection.pack(message, maximumSize: maximumMessageSize) else { return false }
    for connection in connections { _ = connection.send(packed: bytes) }
    return true
  }

  /// Accepts no more devices. The open connections stay open.
  public func close() { listener.close() }

  private func add(_ connection: TCPConnection) {
    let connection = MessageConnection<Message>(
      connection, maximumSize: maximumMessageSize,
      onMessage: { self.messageHandler?($0, $1) },
      onClose: { closed, error in
        self.allConnections.removeAll { $0 === closed }
        self.disconnectHandler?(closed, error)
      })
    allConnections.append(connection)
    connectHandler?(connection)
  }
}
