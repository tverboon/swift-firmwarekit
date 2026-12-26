import Testing

@testable import FirmwareKit

/// All tests that use `WorkQueue` belong in this suite. They share `WorkQueue.main`, so they
/// must run one at a time.
@Suite(.serialized)
struct WorkQueueTests {
  let driver = FakeTaskDriver()

  init() { WorkQueue.restart(with: driver) }

  // MARK: - Main queue

  @Test func aTimerOfAnHourNeedsNoWaiting() {
    var ranAt: Int64?
    WorkQueue.main.after(milliseconds: 3_600_000) { ranAt = Uptime.microseconds }
    driver.run(milliseconds: 3_599_999)
    #expect(ranAt == nil)
    driver.run(milliseconds: 1)
    #expect(ranAt == 3_600_000_000)
    #expect(Uptime.seconds == 3600)
  }

  @Test func aRepeatingTimerStopsWhenCancelled() {
    var runs = 0
    let timer = WorkQueue.main.every(milliseconds: 100) { runs += 1 }
    driver.run(milliseconds: 1050)
    #expect(runs == 10)
    timer.cancel()
    driver.run(milliseconds: 1000)
    #expect(runs == 10)
  }

  @Test func closuresRunInOrder() {
    let log = MainOnly<[Int]>([])
    for number in 1...5 { WorkQueue.main.async { log.value.append(number) } }
    #expect(log.value.isEmpty, "async must not run the closure immediately")
    driver.run(milliseconds: 1)
    #expect(log.value == [1, 2, 3, 4, 5])
  }

  @Test func timersContinueWhileClosuresKeepComing() {
    let isBusy = MainOnly(true)
    var ranAt: Int64?
    @Sendable func comeBack() {
      driver.work(milliseconds: 10)
      if isBusy.value { WorkQueue.main.async(comeBack) }
    }
    WorkQueue.main.async(comeBack)
    WorkQueue.main.after(milliseconds: 50) {
      ranAt = Uptime.microseconds
      isBusy.value = false
    }
    driver.run(milliseconds: 200)
    #expect(ranAt == 50_000)
  }

  @Test func aLateTimerRunsImmediately() {
    var ranAt: Int64?
    WorkQueue.main.after(milliseconds: 10) { driver.work(milliseconds: 100) }
    WorkQueue.main.after(milliseconds: 20) { ranAt = Uptime.microseconds }
    driver.run(milliseconds: 200)
    #expect(ranAt == 110_000)
  }

  // MARK: - Background queue

  @Test func backgroundWorkComesBackToTheMainTask() {
    var answer: Int?
    WorkQueue.background.async {
      WorkQueue.main.isCurrent ? 0 : 42
    } then: { result in
      #expect(WorkQueue.main.isCurrent)
      answer = result
    }
    #expect(answer == nil, "the work must not run immediately")
    driver.run(milliseconds: 1)
    #expect(answer == 42)
  }

  @Test func backgroundJobsRunInOrderOnOneTask() {
    var log: [Int] = []
    #expect(driver.startedTasks == 0, "the task must not start before the first job")
    for number in 1...5 {
      WorkQueue.background.async { number } then: { log.append($0) }
    }
    driver.run(milliseconds: 1)
    #expect(log == [1, 2, 3, 4, 5])
    #expect(driver.startedTasks == 1)
  }

  // MARK: - Sharing values

  @Test func mainOnlyDestroysItsValueOnTheMainTask() {
    final class Probe {
      let onDestroy: () -> Void
      init(_ onDestroy: @escaping () -> Void) { self.onDestroy = onDestroy }
      deinit { onDestroy() }
    }
    var destroyedOnMain: Bool?
    func start() {
      let box = MainOnly(Probe { destroyedOnMain = WorkQueue.main.isCurrent })
      WorkQueue.background.async { _ = box } then: { _ in }
    }
    start()
    #expect(destroyedOnMain == nil)
    driver.run(milliseconds: 1)
    #expect(destroyedOnMain == true)
  }

  @Test func protectedLocksOnlyDuringTheClosure() {
    let counter = Protected(1)
    let lock = driver.locks[0]
    let result = counter.withLock { value in
      #expect(lock.isLocked)
      value += 1
      return value * 10
    }
    #expect(result == 20)
    #expect(!lock.isLocked)
    #expect(counter.withLock { $0 } == 2)
    #expect(lock.uses == 2)
  }
}
