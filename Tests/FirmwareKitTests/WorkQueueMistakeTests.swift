import Testing

@testable import FirmwareKit

/// Mistakes that must stop the program with a clear message. Each runs in its own process.
struct WorkQueueMistakeTests {
  @Test func usingItBeforeTheStart() async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      WorkQueue.main.async {}
    }
    #expect(result.output.contains("call WorkQueue.start(with:) first"))
  }

  @Test func startingItTwice() async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      WorkQueue.start(with: FakeTaskDriver())
      WorkQueue.start(with: FakeTaskDriver())
    }
    #expect(result.output.contains("WorkQueue is already started"))
  }

  @Test func openingMainOnlyInTheBackground() async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      let driver = FakeTaskDriver()
      WorkQueue.start(with: driver)
      let box = MainOnly(1)
      WorkQueue.background.async { box.value } then: { _ in }
      driver.run(milliseconds: 1)
    }
    #expect(result.output.contains("this code must run on the main task"))
  }

  @Test func tooManyClosures() async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      let driver = FakeTaskDriver()
      WorkQueue.start(with: driver)
      for _ in 1...17 { WorkQueue.main.async {} }
    }
    #expect(result.output.contains("main queue is full"))
  }

  @Test func tooManyBackgroundJobs() async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      let driver = FakeTaskDriver()
      WorkQueue.start(with: driver)
      for _ in 1...9 { WorkQueue.background.async {} then: { _ in } }
    }
    #expect(result.output.contains("too many background jobs are waiting"))
  }
}

extension ExitTest.Result? {
  /// What the program said before it stopped.
  var output: String { String(decoding: self?.standardErrorContent ?? [], as: UTF8.self) }
}
