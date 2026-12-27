/// A port where other devices can connect. A `TCPDriver` makes it.
public protocol TCPListeningSocket: AnyObject {
  /// Returns the next device that has connected, or `nil` if there is none now.
  func accept() -> (any TCPSocket)?

  /// Stops listening. This is the last call.
  func close()
}
