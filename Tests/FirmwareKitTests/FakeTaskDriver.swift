import Testing

@testable import FirmwareKit

/// Tasks without FreeRTOS. Everything runs on one thread, and time only passes when the main
/// queue waits. So a test of an hour is done immediately, and always gives the same result.
///
/// `@unchecked`, because only one test at a time uses it.
final class FakeTaskDriver: TaskDriver, @unchecked Sendable {
  private(set) var microseconds: Int64 = 0
  private(set) var isMainTask = true
  private(set) var startedTasks = 0
  private(set) var locks: [FakeLock] = []
  private var backgroundJobs: FakeJobQueue?

  func makeJobQueue(length: Int) -> any JobQueue { FakeJobQueue(length: length, driver: self) }

  func makeLock() -> any Lock {
    locks.append(FakeLock())
    return locks[locks.count - 1]
  }

  func startBackgroundTask(running jobs: any JobQueue) {
    startedTasks += 1
    backgroundJobs = jobs as? FakeJobQueue
  }

  /// Lets time pass during a closure, as if it is slow.
  func work(milliseconds: Int) {
    microseconds += Int64(milliseconds) * 1000
  }

  /// The main queue has nothing to do, so the background task gets its turn.
  fileprivate func mainQueueWaits(atMost limit: Int64?) {
    if let backgroundJobs, !backgroundJobs.isEmpty {
      isMainTask = false
      backgroundJobs.runNext(waitingAtMost: nil)
      isMainTask = true
    } else if let limit {
      #expect(limit >= 0, "the main queue waits a negative time")
      microseconds += limit
    } else {
      fatalError("nothing will ever happen again")
    }
  }

  /// Runs the main queue for some time.
  func run(milliseconds: Int) {
    var isDone = false
    WorkQueue.main.after(milliseconds: milliseconds) { isDone = true }
    while !isDone { WorkQueue.main.runNext() }
  }
}

final class FakeJobQueue: JobQueue, @unchecked Sendable {
  private var jobs: [@Sendable () -> Void] = []
  private let length: Int
  private unowned let driver: FakeTaskDriver

  init(length: Int, driver: FakeTaskDriver) {
    self.length = length
    self.driver = driver
  }

  var isEmpty: Bool { jobs.isEmpty }

  func add(_ action: @escaping @Sendable () -> Void) -> Bool {
    guard jobs.count < length else { return false }
    jobs.append(action)
    return true
  }

  func runNext(waitingAtMost microseconds: Int64?) {
    if jobs.isEmpty {
      driver.mainQueueWaits(atMost: microseconds)
    } else {
      jobs.removeFirst()()
    }
  }
}

final class FakeLock: Lock, @unchecked Sendable {
  private(set) var isLocked = false
  private(set) var uses = 0

  func lock() {
    #expect(!isLocked, "the lock is already locked")
    isLocked = true
    uses += 1
  }

  func unlock() {
    #expect(isLocked, "the lock is not locked")
    isLocked = false
  }
}
