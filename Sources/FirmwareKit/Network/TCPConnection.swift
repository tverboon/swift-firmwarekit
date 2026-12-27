/// An open TCP connection, from a `TCPListener` or a `TCPClient`.
///
/// TCP keeps the bytes in order, but not the parts in which they were sent. Use a `MessageReader`
/// to find messages in them. The bytes are not encrypted.
///
/// It stays open until one of the sides closes it, also if you do not keep it in a variable. Use
/// it only on the main task.
public final class TCPConnection {
  static let checkInterval = 20
  /// `send` refuses more bytes while this many are still waiting.
  private static let maximumUnsent = 8192
  /// How long the last bytes may take after `close()`.
  private static let closeTimeout = 5000

  /// The address of the other side.
  public let address: NetworkAddress
  /// Whether you can send and receive.
  public private(set) var isOpen = true

  private let socket: any TCPSocket
  private var timer: TimerList.Timer?
  private var closeTimer: TimerList.Timer?
  private var receiveHandler: (([UInt8]) -> Void)?
  private var closeHandler: ((TCPError) -> Void)?
  /// For the listener or client that has made this connection.
  private var didClose: ((TCPConnection, TCPError) -> Void)?
  private var unsent: [UInt8] = []
  /// Why this side has closed the connection.
  private var closeReason = TCPError.closed
  private var isUpdatePlanned = false

  init(_ socket: any TCPSocket, didClose: @escaping (TCPConnection, TCPError) -> Void) {
    self.socket = socket
    self.address = socket.address
    self.didClose = didClose
    timer = WorkQueue.main.every(milliseconds: Self.checkInterval) { self.update() }
  }

  /// Sets the closure that gets the bytes when they arrive. Without it, they are lost.
  public func onReceive(_ handler: @escaping ([UInt8]) -> Void) {
    receiveHandler = handler
  }

  /// Sets the closure that runs once, after the connection is closed by you, by the other side, or
  /// because of an error.
  public func onClose(_ handler: @escaping (TCPError) -> Void) {
    closeHandler = handler
  }

  /// Sends bytes to the other side, without waiting for it.
  ///
  /// Returns `false` if none of these bytes will be sent. Then the connection is closed, or the
  /// other side is too slow and more than 8 KB is still waiting.
  @discardableResult
  public func send(_ bytes: [UInt8]) -> Bool {
    guard isOpen, unsent.count < Self.maximumUnsent else { return false }
    unsent += bytes
    planUpdate()
    return true
  }

  /// Closes the connection, after everything is sent.
  public func close() {
    guard isOpen else { return }
    isOpen = false
    closeTimer = WorkQueue.main.after(milliseconds: Self.closeTimeout) { self.finish(self.closeReason) }
    planUpdate()
  }

  /// Closes the connection because of an error. Bytes that are still waiting are lost.
  func close(because error: TCPError) {
    isOpen = false
    unsent = []
    closeReason = error
    planUpdate()
  }

  /// Runs `update` soon, but not inside your own closure. So `onClose` never runs inside `send`.
  private func planUpdate() {
    if isUpdatePlanned { return }
    isUpdatePlanned = true
    WorkQueue.main.after(milliseconds: 0) {
      self.isUpdatePlanned = false
      self.update()
    }
  }

  private func update() {
    guard timer != nil else { return }
    do throws(TCPError) {
      try receive()
      try sendUnsent()
      if !isOpen, unsent.isEmpty { finish(closeReason) }
    } catch {
      // The other side can stop sending, and still wait for the answer.
      if error == .closed { _ = try? sendUnsent() }
      finish(isOpen ? error : closeReason)
    }
  }

  /// Also reads after `close()`, because the other side loses the last bytes if some are unread.
  private func receive() throws(TCPError) {
    // Not everything at once, so that a fast sender does not block the main task.
    for _ in 0..<6 {
      let bytes = try socket.receive(atMost: 1024)
      if bytes.isEmpty { return }
      if isOpen { receiveHandler?(bytes) }
    }
  }

  private func sendUnsent() throws(TCPError) {
    var sent = 0
    defer { unsent.removeFirst(sent) }
    while sent < unsent.count {
      let count = try socket.send(unsent[sent...])
      if count == 0 { return }
      sent += count
    }
  }

  private func finish(_ error: TCPError) {
    guard let timer else { return }
    timer.cancel()
    closeTimer?.cancel()
    // Their closures use this connection, so it must forget them. The same is true for yours, below.
    self.timer = nil
    closeTimer = nil
    isOpen = false
    unsent = []
    socket.close()

    let closeHandler = closeHandler
    let didClose = didClose
    self.receiveHandler = nil
    self.closeHandler = nil
    self.didClose = nil
    closeHandler?(error)
    didClose?(self, error)
  }
}
