/// Waits for other devices to connect over TCP.
///
/// ```swift
/// let listener = TCPListener(port: 4000)
/// listener.onConnect { connection in
///   connection.onReceive { bytes in connection.send(bytes) }  // Sends everything back.
/// }
/// ```
///
/// You can create it before the network is ready. Everyone on the network can connect, without a
/// password. Use it only on the main task.
public final class TCPListener {
  private let socket: any TCPListeningSocket
  private let maximumConnections: Int
  private var timer: TimerList.Timer?
  private var handler: ((TCPConnection) -> Void)?
  /// Also the ones that still send their last bytes.
  private var allConnections: [TCPConnection] = []

  /// Creates a listener with your own driver. The module for your chip can have a shorter `init`.
  ///
  /// More devices than `maximumConnections` can connect, but their connection is closed
  /// immediately. Each connection needs memory.
  public init(driver: any TCPDriver, port: UInt16, maximumConnections: Int = 4) {
    self.maximumConnections = maximumConnections
    do throws(TCPError) {
      socket = try driver.listen(on: port)
    } catch {
      fail("cannot listen on port \(port): \(error)")
    }
    timer = WorkQueue.main.every(milliseconds: TCPConnection.checkInterval) { self.acceptAll() }
  }

  /// All open connections.
  public var connections: [TCPConnection] { allConnections.filter { $0.isOpen } }

  /// Sets the closure that gets each new connection. Set `onReceive` and `onClose` of the
  /// connection there.
  public func onConnect(_ handler: @escaping (TCPConnection) -> Void) {
    self.handler = handler
  }

  /// Stops listening. The open connections stay open.
  public func close() {
    guard let timer else { return }
    timer.cancel()
    self.timer = nil
    handler = nil
    socket.close()
  }

  private func acceptAll() {
    // The closure can call `close()`, so check that each time.
    while timer != nil, let newSocket = socket.accept() {
      guard allConnections.count < maximumConnections else {
        newSocket.close()
        continue
      }
      let connection = TCPConnection(newSocket) { closed, _ in
        self.allConnections.removeAll { $0 === closed }
      }
      allConnections.append(connection)
      handler?(connection)
    }
  }
}
