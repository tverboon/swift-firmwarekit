/// What `TCPListener` and `TCPClient` need from the network. Implement it to support another chip.
///
/// All calls come from the main task, so none of them may wait. The same is true for the sockets.
public protocol TCPDriver: AnyObject {
  /// Starts to accept connections from other devices.
  func listen(on port: UInt16) throws(TCPError) -> any TCPListeningSocket

  /// Finds the address of a device. `host` is a name, or an address such as "192.168.1.20". The
  /// driver runs `completion` on the main task, now or later.
  func findAddress(of host: String, then completion: @escaping (Result<NetworkAddress, TCPError>) -> Void)

  /// Starts to connect. `finishConnecting()` of the socket tells when that is done.
  func connect(to address: NetworkAddress, port: UInt16) throws(TCPError) -> any TCPSocket
}
