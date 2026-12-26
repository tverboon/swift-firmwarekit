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
