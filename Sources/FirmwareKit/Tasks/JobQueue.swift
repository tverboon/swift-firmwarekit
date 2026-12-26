/// Closures that wait for a task to run them, oldest first. All tasks can use it.
public protocol JobQueue: AnyObject, Sendable {
  /// Returns `false` if the queue is full. It never waits, because that could block forever.
  func add(_ action: @escaping @Sendable () -> Void) -> Bool

  /// Waits for the next closure and runs it. Returns if there is none in this time. With `nil`,
  /// it keeps waiting.
  func runNext(waitingAtMost microseconds: Int64?)
}
