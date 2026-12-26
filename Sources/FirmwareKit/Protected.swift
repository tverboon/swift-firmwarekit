/// A value that more than one task can use safely.
///
/// Like `Mutex` in Swift's Synchronization module, which is not available for this chip.
/// `@unchecked`, because the compiler does not know that the lock protects the value.
public final class Protected<Value: Sendable>: @unchecked Sendable {
  private var value: Value
  private let lock = WorkQueue.driver.makeLock()

  public init(_ value: Value) {
    self.value = value
  }

  /// Keep the closure short, because other tasks wait for it.
  public func withLock<Result>(_ body: (inout Value) -> Result) -> Result {
    lock.lock()
    defer { lock.unlock() }
    return body(&value)
  }
}
