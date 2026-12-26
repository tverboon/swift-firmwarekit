/// Prints why the program cannot continue, then stops. ESP-IDF restarts the board.
public func fail(_ message: String) -> Never {
  #if hasFeature(Embedded)
    print("FATAL: \(message)")
    fatalError()
  #else
    fatalError(message)  // On the Mac, this also shows the message in Xcode.
  #endif
}
