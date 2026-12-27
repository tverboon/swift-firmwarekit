/// What a `LocalNetworkDriver` reports about one device while it searches.
public struct LocalNetworkChange: Sendable {
  /// The name of the service.
  public let name: String
  /// `nil` if the device is gone.
  public let device: LocalDevice?

  public init(name: String, device: LocalDevice?) {
    self.name = name
    self.device = device
  }
}
