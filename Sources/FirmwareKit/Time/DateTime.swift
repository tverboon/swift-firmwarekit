/// A date and time as people read it, for example "2026-12-26 09:05:00".
///
/// Use it only to show a time or to look at its parts. To compare or calculate, use `Timestamp`:
/// when summer time ends, the same `DateTime` comes twice.
public struct DateTime: Equatable, Sendable, CustomStringConvertible {
  public let year: Int
  /// 1 is January.
  public let month: Int
  public let day: Int
  public let hour: Int
  public let minute: Int
  public let second: Int
  /// 1 is Monday, and 7 is Sunday.
  public let weekday: Int

  /// `secondsFromUTC` is the difference with UTC at that moment, for example 3600.
  public init(_ moment: Timestamp, secondsFromUTC: Int = 0) {
    // On many chips, an `Int` has 32 bits. That is too small for the seconds after 2038.
    let seconds = Int64(moment.timeIntervalSince1970.rounded(.down)) + Int64(secondsFromUTC)
    let secondsPerDay: Int64 = 86_400
    let days = Int((seconds >= 0 ? seconds : seconds - secondsPerDay + 1) / secondsPerDay)
    let secondOfDay = Int(seconds - Int64(days) * secondsPerDay)

    hour = secondOfDay / 3600
    minute = secondOfDay / 60 % 60
    second = secondOfDay % 60
    weekday = ((days + 3) % 7 + 7) % 7 + 1  // 1 January 1970 was a Thursday.

    // The calendar repeats itself every 400 years. Here a year starts on 1 March, so that a
    // leap day is the last day of the year. Day 0 is 1 March of the year 0.
    let dayNumber = days + 719_468
    let daysPer400Years = 146_097
    let dayOfPeriod = dayNumber % daysPer400Years
    let yearOfPeriod =
      (dayOfPeriod - dayOfPeriod / 1460 + dayOfPeriod / 36_524 - dayOfPeriod / 146_096) / 365
    let dayOfYear = dayOfPeriod - (365 * yearOfPeriod + yearOfPeriod / 4 - yearOfPeriod / 100)
    // From March, the months have 31, 30, 31, 30, 31 days, and then again: 153 days per 5 months.
    let monthFromMarch = (5 * dayOfYear + 2) / 153
    day = dayOfYear - (153 * monthFromMarch + 2) / 5 + 1
    month = monthFromMarch < 10 ? monthFromMarch + 3 : monthFromMarch - 9
    year = dayNumber / daysPer400Years * 400 + yearOfPeriod + (month <= 2 ? 1 : 0)
  }

  /// For example "2026-12-26".
  public var date: String { "\(year)-\(Self.twoDigits(month))-\(Self.twoDigits(day))" }

  /// For example "09:05:00".
  public var time: String {
    "\(Self.twoDigits(hour)):\(Self.twoDigits(minute)):\(Self.twoDigits(second))"
  }

  public var description: String { "\(date) \(time)" }

  private static func twoDigits(_ number: Int) -> String {
    number < 10 ? "0\(number)" : "\(number)"
  }
}
