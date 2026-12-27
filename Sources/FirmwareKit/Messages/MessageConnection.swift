/// One device that is connected to a `MessageServer`. Use it only on the main task.
public final class MessageConnection<Message: Packable> {
  private let connection: TCPConnection
  private let maximumSize: Int
  private var reader: MessageReader<Message>
  private var receivedAt = Uptime.microseconds
  private var timer: TimerList.Timer?

  init(
    _ connection: TCPConnection, maximumSize: Int,
    onMessage: @escaping (Message, MessageConnection) -> Void,
    onClose: @escaping (MessageConnection, TCPError) -> Void
  ) {
    self.connection = connection
    self.maximumSize = maximumSize
    reader = MessageReader(maximumSize: maximumSize)
    connection.onReceive { self.receive($0, onMessage) }
    connection.onClose { error in
      self.timer?.cancel()
      self.timer = nil
      onClose(self, error)
    }
    timer = WorkQueue.main.every(milliseconds: SignOfLife.interval) { self.checkLife() }
  }

  /// The address of the other side.
  public var address: NetworkAddress { connection.address }

  /// Whether you can send and receive.
  public var isOpen: Bool { connection.isOpen }

  /// Sends a message, without waiting for the other side.
  ///
  /// Returns `false` if the message will not be sent. Then the connection is closed, the other side
  /// is too slow, or the message is longer than the maximum.
  @discardableResult
  public func send(_ message: Message) -> Bool {
    guard let bytes = Self.pack(message, maximumSize: maximumSize) else { return false }
    return send(packed: bytes)
  }

  /// Closes the connection, after everything is sent.
  public func close() { connection.close() }

  /// Returns the message with its length, or `nil` if it is longer than the maximum.
  static func pack(_ message: Message, maximumSize: Int) -> [UInt8]? {
    var content = ByteWriter()
    content.write(message)
    guard content.bytes.count <= maximumSize else { return nil }
    var writer = ByteWriter()
    writer.writeMessage(content: content.bytes)
    return writer.bytes
  }

  func send(packed bytes: [UInt8]) -> Bool { connection.send(bytes) }

  private func receive(_ bytes: [UInt8], _ onMessage: (Message, MessageConnection) -> Void) {
    receivedAt = Uptime.microseconds
    reader.add(bytes)
    do throws(MessageError) {
      // The closure can close the connection. Then it gets no more messages.
      while isOpen, let message = try reader.next() { onMessage(message, self) }
    } catch {
      connection.close(because: .invalidMessage)
    }
  }

  private func checkLife() {
    if Uptime.microseconds - receivedAt >= SignOfLife.limit {
      connection.close(because: .lost)
    } else {
      connection.send(SignOfLife.bytes)
    }
  }
}
