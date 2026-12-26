/// A moment in time, which is the same everywhere in the world. `DateTime` makes it readable.
///
/// It is not called `Date`, because the Mac app also uses the one from Foundation.
public struct Timestamp: Equatable, Sendable {
  public let timeIntervalSince1970: Double

  public init(timeIntervalSince1970: Double) {
    self.timeIntervalSince1970 = timeIntervalSince1970
  }
}
