import CESP
import FirmwareKit

/// Tasks, queues and locks from FreeRTOS, the small operating system in ESP-IDF.
///
/// ESP-IDF's watchdog reports a blocked system if one background job calculates for more than
/// 5 seconds, so split such a job.
public final class ESPTaskDriver: TaskDriver {
  /// ESP-IDF runs `app_main` on a task with this name. A task handle can be used from any task.
  nonisolated(unsafe) private let mainTask = xTaskGetHandle("main")

  public init() {}

  public var microseconds: Int64 { esp_timer_get_time() }

  public var isMainTask: Bool { xTaskGetCurrentTaskHandle() == mainTask }

  public func makeJobQueue(length: Int) -> any JobQueue { ESPJobQueue(length: length) }

  public func makeLock() -> any Lock { ESPLock() }

  public func startBackgroundTask(running jobs: any JobQueue) {
    // The main task goes first, then the background task, and then ESP-IDF's idle task (0).
    vTaskPrioritySet(nil, 2)
    let result = xTaskCreatePinnedToCore(
      { context in
        guard let context else { return }
        let jobs = Unmanaged<BackgroundJobs>.fromOpaque(context).takeUnretainedValue().queue
        while true { jobs.runNext(waitingAtMost: nil) }
      },
      "background", 8192, Unmanaged.passRetained(BackgroundJobs(queue: jobs)).toOpaque(), 1, nil, 0)
    if result != 1 { fail("cannot start the background task") }
  }

  /// A C function gets only a pointer, and that must point to a class.
  private final class BackgroundJobs {
    let queue: any JobQueue
    init(queue: any JobQueue) { self.queue = queue }
  }
}
