import Foundation
import Testing

@testable import FirmwareKit

/// A chip and a time server that do nothing by themselves: the test decides what happens.
final class FakeTimeDriver: TimeDriver {
  /// Just started, after losing power.
  var now = Timestamp(timeIntervalSince1970: 3)
  private(set) var questions = 0
  /// The difference with UTC at each moment.
  var timeZone: (Timestamp) -> Int = { _ in 0 }
  private var onUpdate: () -> Void = {}

  func secondsFromUTC(at moment: Timestamp) -> Int { timeZone(moment) }
  func start(_ onUpdate: @escaping () -> Void) { self.onUpdate = onUpdate }
  func askTimeServer() { questions += 1 }

  func answer(_ date: Timestamp) {
    now = date
    onUpdate()
  }
}

struct SystemClockTests {
  private let driver = FakeTimeDriver()
  private let christmas = Timestamp(timeIntervalSince1970: 1_798_156_800)

  @Test func theDateIsUnknownUntilTheServerAnswers() {
    let clock = SystemClock(driver: driver)
    #expect(clock.now == nil)
    clock.update()
    #expect(clock.now == nil)
    driver.answer(christmas)
    #expect(clock.now == christmas)
  }

  @Test func theDateIsKnownImmediatelyAfterARestart() {
    driver.now = christmas
    #expect(SystemClock(driver: driver).now == christmas)
  }

  @Test func eachAnswerRunsTheClosure() {
    let clock = SystemClock(driver: driver)
    var dates: [Timestamp] = []
    clock.onUpdate { dates.append($0) }
    #expect(driver.questions == 0, "it must not ask before Wi-Fi is connected")
    clock.update()
    driver.answer(christmas)
    let later = Timestamp(timeIntervalSince1970: christmas.timeIntervalSince1970 + 3600)
    driver.answer(later)
    #expect(dates == [christmas, later])
    #expect(driver.questions == 1)
  }

  @Test func eachUpdateAsksAgain() {
    let clock = SystemClock(driver: driver)
    clock.update()
    clock.update()
    #expect(driver.questions == 2)
  }

  @Test func anImpossibleAnswerIsIgnored() {
    let clock = SystemClock(driver: driver)
    var isCalled = false
    clock.onUpdate { _ in isCalled = true }
    driver.answer(Timestamp(timeIntervalSince1970: 1_767_225_600))
    #expect(!isCalled)
    #expect(clock.now == nil)
    driver.answer(Timestamp(timeIntervalSince1970: 1_767_225_601))
    #expect(isCalled)
  }

  @Test func localNowIsInOurTimeZone() {
    let clock = SystemClock(driver: driver)
    driver.timeZone = { _ in 3600 }
    #expect(clock.localNow == nil)
    driver.answer(christmas)
    #expect(clock.localNow?.description == "2026-12-25 01:00:00")
  }

  /// The real rules of the Netherlands in 2026, from Apple.
  @Test(arguments: [
    (1_774_745_999, "2026-03-29 01:59:59"), (1_774_746_000, "2026-03-29 03:00:00"),
    (1_792_889_999, "2026-10-25 02:59:59"), (1_792_890_000, "2026-10-25 02:00:00"),
  ])
  func summerTimeStartsAndEndsAtNight(seconds: Double, expected: String) throws {
    let amsterdam = try #require(TimeZone(identifier: "Europe/Amsterdam"))
    let clock = SystemClock(driver: driver)
    driver.timeZone = {
      amsterdam.secondsFromGMT(for: Date(timeIntervalSince1970: $0.timeIntervalSince1970))
    }
    #expect(clock.localTime(at: Timestamp(timeIntervalSince1970: seconds)).description == expected)
  }
}
