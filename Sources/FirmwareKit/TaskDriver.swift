/// What `WorkQueue` needs from the chip. `ESPTaskDriver` is the real one, and the unit tests
/// use a fake one.
public protocol TaskDriver: AnyObject, Sendable {
  /// The time since the start.
  var microseconds: Int64 { get }

  /// Whether this code runs on the main task.
  var isMainTask: Bool { get }

  func makeJobQueue(length: Int) -> any JobQueue
  func makeLock() -> any Lock

  /// Starts a task that keeps running these jobs. The main task must go first.
  func startBackgroundTask(running jobs: any JobQueue)
}

/// Closures that wait for a task to run them, oldest first. All tasks can use it.
public protocol JobQueue: AnyObject, Sendable {
  /// Returns `false` if the queue is full. It never waits, because that could block forever.
  func add(_ action: @escaping @Sendable () -> Void) -> Bool

  /// Waits for the next closure and runs it. Returns if there is none in this time. With `nil`,
  /// it keeps waiting.
  func runNext(waitingAtMost microseconds: Int64?)
}

/// Lets one task at a time continue.
public protocol Lock: AnyObject, Sendable {
  func lock()
  func unlock()
}
