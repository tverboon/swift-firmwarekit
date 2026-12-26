/// The timers of `WorkQueue.main`. All times are in microseconds.
public final class TimerList {
  /// A closure that runs later. Only the main task can use it, so it is not `Sendable`.
  public final class Timer {
    fileprivate var deadline: Int64
    fileprivate let interval: Int64?
    fileprivate let action: () -> Void
    fileprivate var isCancelled = false
    private let list: TimerList

    fileprivate init(deadline: Int64, interval: Int64?, list: TimerList, action: @escaping () -> Void) {
      self.deadline = deadline
      self.interval = interval
      self.list = list
      self.action = action
    }

    /// Stops the timer, so that its closure does not run anymore.
    public func cancel() {
      isCancelled = true
      list.timers.removeAll { $0 === self }
    }
  }

  private var timers: [Timer] = []

  /// When the next closure has to run, or `nil` if there is none.
  var nextDeadline: Int64? {
    timers.lazy.map { $0.deadline }.min()
  }

  /// Runs `action` after `delay`, once or again and again.
  func add(now: Int64, delay: Int64, repeats: Bool, action: @escaping () -> Void) -> Timer {
    let timer = Timer(deadline: now + delay, interval: repeats ? delay : nil, list: self, action: action)
    timers.append(timer)
    return timer
  }

  /// Runs the closures of all timers that should have run by now.
  func runDue(now: Int64) {
    // A copy, because actions can add and cancel timers.
    let due = timers.filter { $0.deadline <= now }
    for timer in due where !timer.isCancelled {
      if let interval = timer.interval {
        timer.deadline = max(timer.deadline + interval, now)
      } else {
        timer.cancel()
      }
      timer.action()
    }
  }
}
