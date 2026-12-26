/// Runs work that has to wait or takes long, so that the main queue can continue.
///
/// It has one task, so it runs one job at a time, in order. The chip has one core: this does
/// not make work faster. Split a calculation of more than 5 seconds, or ESP-IDF's watchdog
/// reports a blocked system.
public final class BackgroundQueue: Sendable {
  private let driver: any TaskDriver
  private let jobs: any JobQueue
  /// The task needs memory for its stack, so it starts with the first job.
  private let isStarted = MainOnly(false)

  init(driver: any TaskDriver) {
    self.driver = driver
    jobs = driver.makeJobQueue(length: 8)
  }

  /// Runs `work` in the background, and then `completion` with its result on the main task.
  ///
  /// Call it on the main task. `completion` can use all your variables. `work` cannot, and the
  /// compiler checks that.
  public func async<Result: Sendable>(
    _ work: @escaping @Sendable () -> Result,
    then completion: @escaping (Result) -> Void
  ) {
    WorkQueue.main.requireCurrent()
    if !isStarted.value {
      isStarted.value = true
      driver.startBackgroundTask(running: jobs)
    }
    let completion = MainOnly(completion)
    let isAdded = jobs.add {
      let result = work()
      WorkQueue.main.async { completion.value(result) }
    }
    if !isAdded { fail("too many background jobs are waiting") }
  }
}
