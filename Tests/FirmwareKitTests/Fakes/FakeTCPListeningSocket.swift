import Testing

@testable import FirmwareKit

/// A port where the test can let devices connect.
final class FakeTCPListeningSocket: TCPListeningSocket {
  private(set) var isClosed = false
  private var waiting: [FakeTCPSocket] = []

  func accept() -> (any TCPSocket)? {
    #expect(!isClosed, "the port is already closed")
    return waiting.isEmpty ? nil : waiting.removeFirst()
  }

  func close() {
    #expect(!isClosed, "the port is closed twice")
    isClosed = true
  }

  /// Another device connects.
  func connectDevice() -> FakeTCPSocket {
    let socket = FakeTCPSocket()
    waiting.append(socket)
    return socket
  }
}
