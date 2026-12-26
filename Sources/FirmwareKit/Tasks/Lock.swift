/// Lets one task at a time continue.
public protocol Lock: AnyObject, Sendable {
  /// Waits until no other task has the lock.
  func lock()
  func unlock()
}
