/// A value that more than one task can use safely.
///
/// Like `Mutex` in Swift's Synchronization module, but it also works on chips without that module.
public final class Protected<Value: Sendable>: @unchecked Sendable {
  // `@unchecked Sendable`, because the compiler does not know that the lock protects this value.
  private var value: Value
  private let lock = WorkQueue.driver.makeLock()

  public init(_ value: Value) {
    self.value = value
  }

  /// Runs a closure that can read and change the value. Keep it short, because other tasks wait.
  public func withLock<Result>(_ body: (inout Value) -> Result) -> Result {
    lock.lock()
    defer { lock.unlock() }
    return body(&value)
  }
}
