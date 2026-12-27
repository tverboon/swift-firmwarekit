import CESP
import FirmwareKit

/// A port of the board where other devices can connect.
final class ESPTCPListeningSocket: TCPListeningSocket {
  private let socket: Int32

  init(port: UInt16) throws(TCPError) {
    socket = lwip_socket(AF_INET, SOCK_STREAM, 0)
    if socket < 0 { throw TCPError(code: last_socket_error()) }
    _ = lwip_fcntl(socket, F_SETFL, O_NONBLOCK)
    // Old connections keep the port for 2 minutes. This allows to listen again before that.
    setOption(socket, SOL_SOCKET, SO_REUSEADDR, 1)

    // Address 0 means all networks of the board, also the ones that come later.
    var local = sockaddr_in(NetworkAddress(rawValue: 0), port: port)
    let result = withUnsafePointer(to: &local) {
      $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
        lwip_bind(socket, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
      }
    }
    if result != 0 || lwip_listen(socket, 4) != 0 {
      let code = last_socket_error()
      lwip_close(socket)
      throw TCPError(code: code)
    }
  }

  func accept() -> (any TCPSocket)? {
    var device = sockaddr_in()
    var size = socklen_t(MemoryLayout<sockaddr_in>.size)
    let accepted = withUnsafeMutablePointer(to: &device) {
      $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { lwip_accept(socket, $0, &size) }
    }
    if accepted < 0 { return nil }
    return ESPTCPSocket(accepted: accepted, from: NetworkAddress(rawValue: device.sin_addr.s_addr))
  }

  func close() {
    lwip_close(socket)
  }
}
