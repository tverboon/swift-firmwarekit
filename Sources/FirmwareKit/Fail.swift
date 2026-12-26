/// Stops the program with a message. Use it for mistakes in the code, and for errors that the
/// program cannot recover from. Most boards then start again.
public func fail(_ message: String) -> Never {
  #if hasFeature(Embedded)
    print("FATAL: \(message)")
    fatalError()
  #else
    fatalError(message)
  #endif
}
