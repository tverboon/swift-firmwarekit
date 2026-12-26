import Testing

@testable import FirmwareKit

struct WiFiEventTests {
  @Test(arguments: [
    (WiFiEvent.connecting(attempt: 2), "Wi-Fi: connecting, attempt 2"),
    (.connected(.test), "Wi-Fi: connected, IP address 192.168.1.20"),
    (.disconnected(.refused, retryIn: 0), "Wi-Fi: refused by the router, trying again now"),
    (.disconnected(.networkNotFound, retryIn: 4), "Wi-Fi: network not found, trying again in 4 s"),
    (.stopped, "Wi-Fi: stopped"),
  ])
  func hasAReadableDescription(event: WiFiEvent, expected: String) {
    #expect(event.description == expected)
  }
}
