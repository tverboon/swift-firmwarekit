import Testing

@testable import FirmwareKit

/// Mistakes that must stop the program with a clear message. Each runs in its own process.
struct TCPMistakeTests {
  @Test func aPortThatIsInUse() async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      WorkQueue.start(with: FakeTaskDriver())
      let network = FakeTCPDriver()
      network.error = .portInUse
      _ = TCPListener(driver: network, port: 4000)
    }
    #expect(result.output.contains("cannot listen on port 4000: the port is already in use"))
  }
}
