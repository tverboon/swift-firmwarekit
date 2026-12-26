import Testing

@testable import FirmwareKit

struct TimerListTests {
  let list = TimerList()

  @Test func runsOnceWhenItIsTime() {
    var runs = 0
    _ = list.add(now: 100, delay: 50, repeats: false) { runs += 1 }
    #expect(list.nextDeadline == 150)

    list.runDue(now: 149)
    #expect(runs == 0)
    list.runDue(now: 150)
    #expect(runs == 1)
    list.runDue(now: 1000)
    #expect(runs == 1)
    #expect(list.nextDeadline == nil)
  }

  @Test func repeatsWithoutDrifting() {
    var runs = 0
    let timer = list.add(now: 0, delay: 100, repeats: true) { runs += 1 }
    // Each run is a little late, but the next one is still planned on the full 100.
    list.runDue(now: 103)
    #expect(list.nextDeadline == 200)
    list.runDue(now: 207)
    #expect(list.nextDeadline == 300)
    #expect(runs == 2)
    timer.cancel()
  }

  @Test func doesNotCatchUpAllMissedRuns() {
    var runs = 0
    let timer = list.add(now: 0, delay: 100, repeats: true) { runs += 1 }
    list.runDue(now: 1000)
    #expect(runs == 1)
    #expect(list.nextDeadline == 1000)
    list.runDue(now: 1000)
    #expect(runs == 2)
    #expect(list.nextDeadline == 1100)
    timer.cancel()
  }

  @Test func findsTheFirstDeadline() {
    _ = list.add(now: 0, delay: 300, repeats: false) {}
    let first = list.add(now: 0, delay: 100, repeats: false) {}
    _ = list.add(now: 0, delay: 200, repeats: false) {}
    #expect(list.nextDeadline == 100)
    first.cancel()
    #expect(list.nextDeadline == 200)
    list.runDue(now: 300)
  }

  @Test func aTimerCanCancelItself() {
    var runs = 0
    var timer: TimerList.Timer?
    timer = list.add(now: 0, delay: 10, repeats: true) {
      runs += 1
      if runs == 3 { timer?.cancel() }
    }
    for now in stride(from: Int64(10), through: 100, by: 10) { list.runDue(now: now) }
    #expect(runs == 3)
    #expect(list.nextDeadline == nil)
  }

  @Test func aTimerCanCancelAnotherThatIsAlsoDue() {
    var secondRan = false
    var second: TimerList.Timer?
    _ = list.add(now: 0, delay: 10, repeats: false) { second?.cancel() }
    second = list.add(now: 0, delay: 10, repeats: false) { secondRan = true }
    list.runDue(now: 10)
    #expect(!secondRan)
  }

  /// Otherwise, a closure that adds itself again would block the main queue forever.
  @Test func aNewTimerWaitsForTheNextRound() {
    var newRan = false
    _ = list.add(now: 0, delay: 10, repeats: false) {
      _ = list.add(now: 10, delay: 0, repeats: false) { newRan = true }
    }
    list.runDue(now: 10)
    #expect(!newRan)
    list.runDue(now: 10)
    #expect(newRan)
  }

  @Test func releasesTheClosureAfterwards() {
    final class Probe {}
    weak var once: Probe?
    weak var cancelled: Probe?
    do {
      let a = Probe(), b = Probe()
      (once, cancelled) = (a, b)
      _ = list.add(now: 0, delay: 10, repeats: false) { _ = a }
      list.add(now: 0, delay: 10, repeats: true) { _ = b }.cancel()
    }
    list.runDue(now: 10)
    #expect(once == nil)
    #expect(cancelled == nil)
  }
}
