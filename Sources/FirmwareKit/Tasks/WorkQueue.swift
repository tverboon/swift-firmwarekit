/// The places where closures can run, like `DispatchQueue` on Apple platforms.
///
/// - `WorkQueue.main` is for almost everything: events, timers and short jobs.
/// - `WorkQueue.background` is for work that has to wait or takes long.
///
/// There are only these two. Most small chips have one core, so more queues do not make them faster.
public enum WorkQueue {
  private struct Parts {
    let driver: any TaskDriver
    let main: MainQueue
    let background: BackgroundQueue
  }

  /// `nonisolated(unsafe)` is safe here: `start` sets it once, before other tasks can use it.
  nonisolated(unsafe) private static var parts: Parts?

  /// Call this first, on the main task. The module for your chip has the driver.
  ///
  /// `MainOnly`, `Protected` and `Uptime` need it too.
  public static func start(with driver: any TaskDriver) {
    if parts != nil { fail("WorkQueue is already started") }
    restart(with: driver)
  }

  /// Replaces the queues if they exist already.
  static func restart(with driver: any TaskDriver) {
    if !driver.isMainTask { fail("start WorkQueue on the main task") }
    // The old queues use `parts` while they are destroyed, so keep them until it has changed.
    let old = parts
    parts = Parts(
      driver: driver, main: MainQueue(driver: driver), background: BackgroundQueue(driver: driver))
    withExtendedLifetime(old) {}
  }

  /// Runs closures on the main task, one at a time.
  public static var main: MainQueue { started.main }
  /// Runs work that has to wait or takes long.
  public static var background: BackgroundQueue { started.background }
  static var driver: any TaskDriver { started.driver }

  private static var started: Parts {
    guard let parts else { fail("call WorkQueue.start(with:) first") }
    return parts
  }
}
