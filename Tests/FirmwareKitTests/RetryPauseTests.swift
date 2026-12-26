import Testing

@testable import FirmwareKit

struct RetryPauseTests {
  @Test func doublesUpTo30Seconds() {
    #expect((1...8).map(RetryPause.seconds) == [1, 2, 4, 8, 16, 30, 30, 30])
  }

  @Test func staysValidForEveryAttempt() {
    #expect(RetryPause.seconds(afterAttempt: 0) == 1)
    #expect(RetryPause.seconds(afterAttempt: .max) == 30)
  }
}
