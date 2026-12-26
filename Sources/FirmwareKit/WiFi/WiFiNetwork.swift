/// The name and password of a Wi-Fi network.
public struct WiFiNetwork: Sendable {
  /// The name of the network, which has 1 to 32 bytes.
  public let ssid: String
  /// It has 8 to 63 characters.
  public let password: String

  public init(ssid: String, password: String) {
    self.ssid = ssid
    self.password = password
  }
}
