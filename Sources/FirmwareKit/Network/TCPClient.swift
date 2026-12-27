/// Connects to another device over TCP, and keeps it connected.
///
/// ```swift
/// let client = TCPClient(host: "192.168.1.20", port: 4000)
/// client.onConnect { connection in
///   connection.onReceive { bytes in print(bytes.count) }
///   connection.send([1, 2, 3])
/// }
/// client.connect()
/// ```
///
/// It never gives up: after a failure it waits 1, 2, 4... up to 30 seconds and tries again. A
/// connection that is closed within 10 seconds is also a failure, for example because the other
/// side has no room.
///
/// Create one client for each other device, and keep using it: closures that use the client itself
/// keep it in memory, also after `disconnect()`. Use it only on the main task.
public final class TCPClient {
  private enum State {
    case stopped
    /// Looking for the address, or waiting for the other side.
    case connecting
    case connected(TCPConnection)
    /// Waiting for the next attempt.
    case waiting
  }

  /// How long one attempt may take.
  private static let timeout = 10_000

  private let driver: any TCPDriver
  private let host: String
  private let port: UInt16
  private var connectHandler: ((TCPConnection) -> Void)?
  private var disconnectHandler: ((TCPError, Int) -> Void)?
  private var state = State.stopped
  /// Goes back to 0 after a connection that was good for some time.
  private var attempt = 0
  private var connectedAt: Int64 = 0
  /// Changes after each attempt, to recognize an address that is found too late.
  private var attemptID = 0
  private var socket: (any TCPSocket)?
  private var checkTimer: TimerList.Timer?
  /// The end of this attempt, or the start of the next one.
  private var timer: TimerList.Timer?

  /// Creates a client with your own driver. The module for your chip can have a shorter `init`.
  ///
  /// `host` is a name, or an address such as "192.168.1.20".
  public init(driver: any TCPDriver, host: String, port: UInt16) {
    self.driver = driver
    self.host = host
    self.port = port
  }

  /// The open connection, or `nil` if there is none now.
  public var connection: TCPConnection? {
    if case .connected(let connection) = state, connection.isOpen { return connection }
    return nil
  }

  /// Sets the closure that gets each new connection. Set `onReceive` and `onClose` of the
  /// connection there.
  public func onConnect(_ handler: @escaping (TCPConnection) -> Void) {
    connectHandler = handler
  }

  /// Sets the closure that runs when an attempt has failed or the connection is closed. It also
  /// gets the number of seconds until the next attempt. It does not run after `disconnect()`.
  public func onDisconnect(_ handler: @escaping (_ error: TCPError, _ retryIn: Int) -> Void) {
    disconnectHandler = handler
  }

  /// Connects, and connects again each time the connection is closed.
  ///
  /// If it is waiting for the next attempt, it tries immediately. So call this when the network is
  /// back.
  public func connect() {
    switch state {
    case .connecting, .connected: return
    case .stopped, .waiting: break
    }
    endAttempt()
    attempt = 0
    startAttempt()
  }

  /// Closes the connection, and stays offline until you call `connect()`.
  public func disconnect() {
    let connection = connection
    state = .stopped
    endAttempt()
    connection?.close()
  }

  // MARK: - Connecting

  private func startAttempt() {
    attempt += 1
    state = .connecting
    timer = WorkQueue.main.after(milliseconds: Self.timeout) { self.retryLater(.timedOut) }
    let id = attemptID
    driver.findAddress(of: host) { result in
      guard id == self.attemptID else { return }
      switch result {
      case .success(let address): self.openSocket(to: address)
      case .failure(let error): self.retryLater(error)
      }
    }
  }

  private func openSocket(to address: NetworkAddress) {
    do throws(TCPError) {
      socket = try driver.connect(to: address, port: port)
      checkTimer = WorkQueue.main.every(milliseconds: TCPConnection.checkInterval) { self.checkSocket() }
    } catch {
      retryLater(error)
    }
  }

  private func checkSocket() {
    guard let socket else { return }
    do throws(TCPError) {
      guard try socket.finishConnecting() else { return }
    } catch {
      retryLater(error)
      return
    }
    self.socket = nil  // It belongs to the connection now.
    endAttempt()
    connectedAt = Uptime.microseconds
    let connection = TCPConnection(socket) { closed, error in
      guard case .connected(let current) = self.state, current === closed else { return }
      if Uptime.microseconds - self.connectedAt >= 10_000_000 { self.attempt = 0 }
      self.retryLater(error)
    }
    state = .connected(connection)
    connectHandler?(connection)
  }

  // The closure can call `connect()` and `disconnect()`, so call it last.
  private func retryLater(_ error: TCPError) {
    endAttempt()
    state = .waiting
    let seconds = RetryPause.seconds(afterAttempt: attempt)
    timer = WorkQueue.main.after(milliseconds: seconds * 1000) { self.startAttempt() }
    disconnectHandler?(error, seconds)
  }

  private func endAttempt() {
    attemptID += 1
    checkTimer?.cancel()
    checkTimer = nil
    timer?.cancel()
    timer = nil
    socket?.close()
    socket = nil
  }
}
