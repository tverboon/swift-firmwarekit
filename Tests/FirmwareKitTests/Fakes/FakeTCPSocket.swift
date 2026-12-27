import Testing

@testable import FirmwareKit

/// One side of a connection. The test plays the other side.
final class FakeTCPSocket: TCPSocket {
  let address: NetworkAddress
  private(set) var isClosed = false
  /// Everything that the other side has received.
  private(set) var sent: [UInt8] = []
  /// How many bytes the other side still accepts.
  var room = Int.max
  private var arrived: [UInt8] = []
  private var error: TCPError?
  private var isConnected = false

  init(address: NetworkAddress = .test) { self.address = address }

  func finishConnecting() throws(TCPError) -> Bool {
    #expect(!isClosed, "the socket is already closed")
    if let error { throw error }
    return isConnected
  }

  func receive(atMost count: Int) throws(TCPError) -> [UInt8] {
    #expect(!isClosed, "the socket is already closed")
    if arrived.isEmpty, let error { throw error }
    defer { arrived.removeFirst(min(count, arrived.count)) }
    return Array(arrived.prefix(count))
  }

  func send(_ bytes: ArraySlice<UInt8>) throws(TCPError) -> Int {
    #expect(!isClosed, "the socket is already closed")
    // After `.closed`, the other side can still receive.
    if let error, error != .closed { throw error }
    let accepted = bytes.prefix(room)
    room -= accepted.count
    sent += accepted
    return accepted.count
  }

  func close() {
    #expect(!isClosed, "the socket is closed twice")
    isClosed = true
  }

  // MARK: - What the other side does

  func acceptConnection() { isConnected = true }
  func sendBytes(_ bytes: [UInt8]) { arrived += bytes }
  /// After the bytes that have arrived.
  func stop(with error: TCPError) { self.error = error }
}
