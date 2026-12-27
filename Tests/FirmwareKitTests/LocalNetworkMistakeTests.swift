import Testing

@testable import FirmwareKit

/// Mistakes that must stop the program with a clear message. Each runs in its own process.
struct LocalNetworkMistakeTests {
  @Test func aNameWithASpace() async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      _ = LocalNetwork(driver: FakeLocalNetworkDriver(), name: "my lamp")
    }
    #expect(result.output.contains("a name on the network must have"))
  }

  @Test(arguments: ["lamp", "_lamp", "lamp._tcp", "_lamp._http", "_lamp._tcp.local", "_a-name-of-16-chr._tcp"])
  func aWrongServiceType(_ text: String) async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      [text = text as String] in
      _ = LocalServiceType(text)
    }
    #expect(result.output.contains("a service type must look like _lamp._tcp"))
  }
}
