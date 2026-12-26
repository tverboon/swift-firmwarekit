/// Sends web requests. `ESPWebClient` is the real one, and the unit tests use a fake one.
public protocol WebClient: AnyObject {
  /// Returns immediately. `completion` runs later, on the main task.
  func get(_ url: String, then completion: @escaping (Result<[UInt8], WebError>) -> Void)
}
