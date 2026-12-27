import CESP
import FirmwareKit

/// One TCP connection of ESP-IDF.
final class ESPTCPSocket: TCPSocket {
  let address: NetworkAddress
  private let socket: Int32
  private let port: UInt16

  /// Starts to connect.
  init(connectingTo address: NetworkAddress, port: UInt16) throws(TCPError) {
    let socket = lwip_socket(AF_INET, SOCK_STREAM, 0)
    if socket < 0 { throw TCPError(connectingFailedWith: last_socket_error()) }
    self.socket = socket
    self.address = address
    self.port = port
    configure()
    do throws(TCPError) {
      _ = try startConnecting()
    } catch {
      close()
      throw error
    }
  }

  /// A connection that another device has started.
  init(accepted socket: Int32, from address: NetworkAddress) {
    self.socket = socket
    self.address = address
    port = 0
    configure()
  }

  func finishConnecting() throws(TCPError) -> Bool {
    var code: Int32 = 0
    var size = socklen_t(MemoryLayout<Int32>.size)
    lwip_getsockopt(socket, SOL_SOCKET, SO_ERROR, &code, &size)
    if code != 0 { throw TCPError(connectingFailedWith: code) }
    return try startConnecting()
  }

  func receive(atMost count: Int) throws(TCPError) -> [UInt8] {
    var result = 0
    // At most 1024 bytes fit on the stack, so an empty check needs no memory from the heap.
    let bytes = withUnsafeTemporaryAllocation(byteCount: count, alignment: 1) { buffer in
      result = Int(lwip_recv(socket, buffer.baseAddress, buffer.count, 0))
      return result > 0 ? Array(buffer[..<result]) : []
    }
    if result == 0 { throw .closed }
    if result < 0 { try Self.throwUnlessBusy() }
    return bytes
  }

  func send(_ bytes: ArraySlice<UInt8>) throws(TCPError) -> Int {
    let result = bytes.withUnsafeBytes { Int(lwip_send(socket, $0.baseAddress, $0.count, 0)) }
    if result < 0 { try Self.throwUnlessBusy() }
    return max(0, result)
  }

  func close() {
    lwip_close(socket)
  }

  /// Can be called again, to ask whether the connection is ready.
  private func startConnecting() throws(TCPError) -> Bool {
    var target = sockaddr_in(address, port: port)
    let result = withUnsafePointer(to: &target) {
      $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
        lwip_connect(socket, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
      }
    }
    if result == 0 { return true }
    switch last_socket_error() {
    case EISCONN: return true
    case EINPROGRESS, EALREADY: return false
    case let code: throw TCPError(connectingFailedWith: code)
    }
  }

  private func configure() {
    _ = lwip_fcntl(socket, F_SETFL, O_NONBLOCK)
    // Sends small messages immediately.
    setOption(socket, IPPROTO_TCP, TCP_NODELAY, 1)
    // Notices within 25 seconds that the other side is gone, also if nobody sends anything.
    setOption(socket, SOL_SOCKET, SO_KEEPALIVE, 1)
    setOption(socket, IPPROTO_TCP, TCP_KEEPIDLE, 10)
    setOption(socket, IPPROTO_TCP, TCP_KEEPINTVL, 5)
    setOption(socket, IPPROTO_TCP, TCP_KEEPCNT, 3)
  }

  /// "Busy" means that there are no bytes to read, or that there is no room to send.
  private static func throwUnlessBusy() throws(TCPError) {
    let code = last_socket_error()
    if code != EWOULDBLOCK { throw TCPError(connectionEndedWith: code) }
  }
}

/// Only fails for a mistake in this driver.
func setOption(_ socket: Int32, _ level: Int32, _ option: Int32, _ value: Int32) {
  var value = value
  if lwip_setsockopt(socket, level, option, &value, socklen_t(MemoryLayout<Int32>.size)) != 0 {
    fail("cannot set option \(option) of a socket")
  }
}

extension TCPError {
  /// ESP-IDF uses the same codes for other problems when a connection is open.
  init(connectingFailedWith code: Int32) {
    switch code {
    case ECONNRESET, ECONNREFUSED: self = .refused
    case ECONNABORTED, ETIMEDOUT: self = .timedOut
    default: self.init(code: code)
    }
  }

  fileprivate init(connectionEndedWith code: Int32) {
    switch code {
    case ECONNRESET, ENOTCONN: self = .closed
    case ECONNABORTED, ETIMEDOUT: self = .lost
    default: self.init(code: code)
    }
  }

  init(code: Int32) {
    switch code {
    case EHOSTUNREACH, ENETUNREACH: self = .noNetwork
    case EADDRINUSE: self = .portInUse
    case ENFILE, ENOBUFS, ENOMEM: self = .noFreeSocket
    default: self = .other(code: Int(code))
    }
  }
}

extension sockaddr_in {
  init(_ address: NetworkAddress, port: UInt16) {
    self.init()
    sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
    sin_family = sa_family_t(AF_INET)
    sin_port = port.bigEndian
    sin_addr.s_addr = address.rawValue
  }
}
