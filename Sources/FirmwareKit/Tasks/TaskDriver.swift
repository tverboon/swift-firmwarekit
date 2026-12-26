/// What `WorkQueue` needs from the system that runs the tasks. Implement it to support another
/// chip.
public protocol TaskDriver: AnyObject, Sendable {
  /// The time since the start.
  var microseconds: Int64 { get }

  /// Whether this code runs on the main task.
  var isMainTask: Bool { get }

  /// Creates a queue with room for `length` closures.
  func makeJobQueue(length: Int) -> any JobQueue

  func makeLock() -> any Lock

  /// Starts a task that keeps running these jobs. The main task must go first.
  func startBackgroundTask(running jobs: any JobQueue)
}
