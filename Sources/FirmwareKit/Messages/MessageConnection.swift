/// One device that is connected to a `MessageServer`. Use it only on the main task.
public final class MessageConnection<Message: Packable> {
  private let connection: TCPConnection
  private let maximumSize: Int
  private var reader: MessageReader<Message>
  private var receivedAt = Uptime.microseconds
  private var timer: TimerList.Timer?

  init(
    _ connection: TCPConnection, maximumSize: Int,
    onReceive: @escaping (Message, MessageConnection) -> Void,
    onClose: @escaping (MessageConnection, TCPError) -> Void
  ) {
    self.connection = connection
    self.maximumSize = maximumSize
    reader = MessageReader(maximumSize: maximumSize)
    connection.onReceive { self.receive($0, onReceive) }
    connection.onClose { error in
      self.timer?.cancel()
      self.timer = nil
      onClose(self, error)
    }
    timer = WorkQueue.main.every(milliseconds: Heartbeat.interval * 1000) { self.sendHeartbeat() }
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

  private func receive(_ bytes: [UInt8], _ onReceive: (Message, MessageConnection) -> Void) {
    receivedAt = Uptime.microseconds
    reader.add(bytes)
    do throws(MessageError) {
      // The closure can close the connection. Then it gets no more messages.
      while isOpen, let message = try reader.next() { onReceive(message, self) }
    } catch {
      connection.close(because: .invalidMessage)
    }
  }

  /// Or closes the connection, if the other side is gone.
  private func sendHeartbeat() {
    if Uptime.microseconds - receivedAt >= Int64(Heartbeat.timeout) * 1_000_000 {
      connection.close(because: .lost)
    } else {
      connection.send(Heartbeat.bytes)
    }
  }
}
