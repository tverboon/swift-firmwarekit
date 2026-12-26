@testable import FirmwareKit

/// Closures that wait for the test to run them.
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
