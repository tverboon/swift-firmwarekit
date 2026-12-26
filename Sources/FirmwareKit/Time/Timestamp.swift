/// A moment in time, which is the same everywhere in the world. `DateTime` makes it readable.
///
/// It is not called `Date`, so that you can use it together with Foundation.
public struct Timestamp: Equatable, Sendable {
  /// The seconds since 1 January 1970, in UTC.
  public let timeIntervalSince1970: Double

  public init(timeIntervalSince1970: Double) {
    self.timeIntervalSince1970 = timeIntervalSince1970
  }
}
