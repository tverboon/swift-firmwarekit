/// Runs closures on the main task, one at a time.
///
/// Drivers can call back on their own tasks. `async` moves that work to the main task, so
/// closures can safely share variables.
public final class MainQueue: Sendable {
  private let driver: any TaskDriver
  private let timers = MainOnly(TimerList())
  private let jobs: any JobQueue

  init(driver: any TaskDriver) {
    self.driver = driver
    jobs = driver.makeJobQueue(length: 16)
  }

  /// Whether this code runs on the main task.
  public var isCurrent: Bool { driver.isMainTask }

  /// Stops the program if this is not the main task.
  public func requireCurrent() {
    if !isCurrent { fail("this code must run on the main task") }
  }

  /// Runs a closure on the main task. Can be called from any task, but not from an interrupt.
  ///
  /// Use it to come from another task to the main task. On the main task itself, use
  /// `after(milliseconds: 0)`, because that closure can use all your variables.
  public func async(_ work: @escaping @Sendable () -> Void) {
    if !jobs.add(work) { fail("main queue is full, is a closure blocking the main task?") }
  }

  /// Runs a closure once, after some time. Call it on the main task.
  @discardableResult
  public func after(milliseconds: Int, _ work: @escaping () -> Void) -> TimerList.Timer {
    add(milliseconds, repeats: false, work)
  }

  /// Runs a closure again and again, until you cancel the timer. Call it on the main task.
  @discardableResult
  public func every(milliseconds: Int, _ work: @escaping () -> Void) -> TimerList.Timer {
    add(milliseconds, repeats: true, work)
  }

  /// Runs all timers and closures. This is the last line of the program, because it never returns.
  public func runForever() -> Never {
    while true { runNext() }
  }

  /// Waits for one closure and runs it, but waits no longer than until the next timer. Then runs
  /// the timers that are due.
  func runNext() {
    let deadline = timers.value.nextDeadline
    jobs.runNext(waitingAtMost: deadline.map { max(0, $0 - driver.microseconds) })
    timers.value.runDue(now: driver.microseconds)
  }

  private func add(_ milliseconds: Int, repeats: Bool, _ work: @escaping () -> Void) -> TimerList.Timer {
    timers.value.add(
      now: driver.microseconds, delay: Int64(milliseconds) * 1000, repeats: repeats, action: work)
  }
}
