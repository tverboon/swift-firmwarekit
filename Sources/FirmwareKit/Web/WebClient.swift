/// Sends web requests. The module for your chip can have one.
public protocol WebClient: AnyObject {
  /// Asks for the data at `url`. Returns immediately, and runs `completion` later on the main task.
  func get(_ url: String, then completion: @escaping (Result<[UInt8], WebError>) -> Void)
}
