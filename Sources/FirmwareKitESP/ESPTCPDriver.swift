import CESP
import FirmwareKit

/// TCP connections with the sockets of ESP-IDF. They never wait, so they need no task of their own.
///
/// ESP-IDF can have 10 sockets by default. Change `CONFIG_LWIP_MAX_SOCKETS` if you need more.
public final class ESPTCPDriver: TCPDriver {
  public init() {
    // Sockets need this, also without Wi-Fi. It does nothing if Wi-Fi has already called it.
    check(esp_netif_init(), "esp_netif_init")
  }

  public func listen(on port: UInt16) throws(TCPError) -> any TCPListeningSocket {
    try ESPTCPListeningSocket(port: port)
  }

  public func findAddress(
    of host: String, then completion: @escaping (Result<NetworkAddress, TCPError>) -> Void
  ) {
    var address = esp_ip4_addr_t()
    if esp_netif_str_to_ip4(host, &address) == ESP_OK {
      completion(.success(NetworkAddress(rawValue: address.addr)))
    } else {
      WorkQueue.background.async { Self.lookUp(host) } then: { completion($0) }
    }
  }

  public func connect(to address: NetworkAddress, port: UInt16) throws(TCPError) -> any TCPSocket {
    try ESPTCPSocket(connectingTo: address, port: port)
  }

  /// Asks the name server, which can take many seconds.
  private static func lookUp(_ host: String) -> Result<NetworkAddress, TCPError> {
    var hints = addrinfo()
    hints.ai_family = AF_INET
    hints.ai_socktype = SOCK_STREAM
    var list: UnsafeMutablePointer<addrinfo>?
    guard lwip_getaddrinfo(host, nil, &hints, &list) == 0, let list else { return .failure(.unknownHost) }
    defer { lwip_freeaddrinfo(list) }
    guard let address = list.pointee.ai_addr else { return .failure(.unknownHost) }
    return .success(
      address.withMemoryRebound(to: sockaddr_in.self, capacity: 1) {
        NetworkAddress(rawValue: $0.pointee.sin_addr.s_addr)
      })
  }
}

extension TCPListener {
  /// Uses the network of the board. You can create it before Wi-Fi is connected.
  ///
  /// More devices than `maximumConnections` can connect, but their connection is closed
  /// immediately. Each connection needs memory.
  public convenience init(port: UInt16, maximumConnections: Int = 4) {
    self.init(driver: ESPTCPDriver(), port: port, maximumConnections: maximumConnections)
  }
}

extension MessageServer {
  /// Uses the network of the board. You can create it before Wi-Fi is connected.
  ///
  /// More devices than `maximumConnections` are refused. `maximumMessageSize` is in bytes, and must
  /// be the same for the clients.
  public convenience init(port: UInt16, maximumConnections: Int = 4, maximumMessageSize: Int = 1024) {
    self.init(
      driver: ESPTCPDriver(), port: port, maximumConnections: maximumConnections,
      maximumMessageSize: maximumMessageSize)
  }
}

extension MessageClient {
  /// Uses the network of the board. `host` is a name, or an address such as "192.168.1.20".
  /// `maximumMessageSize` is in bytes, and must be the same for the server.
  public convenience init(host: String, port: UInt16, maximumMessageSize: Int = 1024) {
    self.init(driver: ESPTCPDriver(), host: host, port: port, maximumMessageSize: maximumMessageSize)
  }
}

extension TCPClient {
  /// Uses the network of the board. `host` is a name, or an address such as "192.168.1.20".
  public convenience init(host: String, port: UInt16) {
    self.init(driver: ESPTCPDriver(), host: host, port: port)
  }
}
