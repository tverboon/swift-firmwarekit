import Foundation
import Testing

@testable import FirmwareKit

struct DateTimeTests {
  @Test func everyDayUntil2200IsTheSameAsInFoundation() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    // Also starts before 1970. The odd step gives each day another time.
    for seconds in stride(from: -200_000_000.0, to: 7_258_118_400, by: 86_400 + 61) {
      let time = DateTime(Timestamp(timeIntervalSince1970: seconds))
      let expected = calendar.dateComponents(
        [.year, .month, .day, .hour, .minute, .second, .weekday], from: Date(timeIntervalSince1970: seconds))
      let isSame =
        time.year == expected.year && time.month == expected.month && time.day == expected.day
        && time.hour == expected.hour && time.minute == expected.minute && time.second == expected.second
        && time.weekday % 7 + 1 == expected.weekday  // For Apple, 1 is Sunday.
      try #require(isSame, "\(time) is wrong, it must be \(expected)")
    }
  }

  @Test func theTextAlwaysHasTwoDigits() {
    let time = DateTime(Timestamp(timeIntervalSince1970: 1_767_501_309))
    #expect(time.date == "2026-01-04")
    #expect(time.time == "04:35:09")
    #expect(time.description == "2026-01-04 04:35:09")
    #expect(time.weekday == 7)
  }

  @Test func theDifferenceWithUTCCanChangeTheDay() {
    let newYear = Timestamp(timeIntervalSince1970: 1_798_761_600)
    #expect(DateTime(newYear).description == "2027-01-01 00:00:00")
    #expect(DateTime(newYear, secondsFromUTC: -1).description == "2026-12-31 23:59:59")
    #expect(DateTime(newYear, secondsFromUTC: 19_800).description == "2027-01-01 05:30:00")
  }

  @Test func partsOfASecondAreLeftOut() {
    #expect(DateTime(Timestamp(timeIntervalSince1970: 0.9)).second == 0)
    #expect(DateTime(Timestamp(timeIntervalSince1970: -0.1)).description == "1969-12-31 23:59:59")
  }
}
