/// Why a web request has no result.
public enum WebError: Error, Equatable, CustomStringConvertible {
  /// Without the date, it is impossible to check whether a certificate is still valid.
  case unknownDate
  /// Also when the server's certificate is not valid.
  case noConnection
  /// The server refused the request, for example with 404 or 503.
  case status(Int)
  /// The answer is too long, or stopped halfway.
  case incomplete
  /// The answer is complete, but the program cannot read it. For use in your own code.
  case unexpectedAnswer

  public var description: String {
    switch self {
    case .unknownDate: return "the date is not known yet"
    case .noConnection: return "no connection to the server"
    case .status(let code): return "the server answered with status \(code)"
    case .incomplete: return "the answer is incomplete"
    case .unexpectedAnswer: return "the answer has an unexpected format"
    }
  }
}
