import Testing

extension ExitTest.Result? {
  /// What the program said before it stopped.
  var output: String { String(decoding: self?.standardErrorContent ?? [], as: UTF8.self) }
}
