/// One TCP connection of a `TCPDriver`.
public protocol TCPSocket: AnyObject {
  /// The other side of the connection.
  var address: NetworkAddress { get }

  /// Returns whether the connection is ready to use. Throws if connecting has failed.
  func finishConnecting() throws(TCPError) -> Bool

  /// Returns bytes that have arrived, or no bytes if there are none now. Throws `.closed` if the
  /// other side has closed the connection, but only after all bytes are read.
  func receive(atMost count: Int) throws(TCPError) -> [UInt8]

  /// Sends as many of these bytes as possible now, and returns how many.
  func send(_ bytes: ArraySlice<UInt8>) throws(TCPError) -> Int

  /// Closes the connection. What `send` has accepted still arrives. This is the last call.
  func close()
}
