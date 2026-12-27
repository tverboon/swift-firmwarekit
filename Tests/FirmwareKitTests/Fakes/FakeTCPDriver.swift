@testable import FirmwareKit

/// A network that does nothing by itself: the test decides what happens.
final class FakeTCPDriver: TCPDriver {
  let port = FakeTCPListeningSocket()
  private(set) var listeningPorts: [UInt16] = []
  /// One for each attempt to connect.
  private(set) var sockets: [FakeTCPSocket] = []
  private(set) var searches = 0
  /// Set this to let everything fail that does not need another device.
  var error: TCPError?
  /// Set this to `false` to answer later, with `answerSearch`.
  var findsAddressImmediately = true
  private var answers: [(Result<NetworkAddress, TCPError>) -> Void] = []

  func listen(on port: UInt16) throws(TCPError) -> any TCPListeningSocket {
    if let error { throw error }
    listeningPorts.append(port)
    return self.port
  }

  func findAddress(of host: String, then completion: @escaping (Result<NetworkAddress, TCPError>) -> Void) {
    searches += 1
    if findsAddressImmediately { completion(.success(.test)) } else { answers.append(completion) }
  }

  func connect(to address: NetworkAddress, port: UInt16) throws(TCPError) -> any TCPSocket {
    if let error { throw error }
    let socket = FakeTCPSocket(address: address)
    sockets.append(socket)
    return socket
  }

  /// Answers the oldest search.
  func answerSearch(_ result: Result<NetworkAddress, TCPError>) {
    answers.removeFirst()(result)
  }
}
