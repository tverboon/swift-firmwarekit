import Testing

@testable import FirmwareKit

/// Mistakes that must stop the program with a clear message. Each runs in its own process.
struct MatterMistakeTests {
  @Test func noAccessories() async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      WorkQueue.start(with: FakeTaskDriver())
      _ = MatterManager(driver: FakeMatterDriver(), accessories: [])
    }
    #expect(result.output.contains("Matter needs at least one accessory"))
  }

  @Test func theSameAccessoryTwice() async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      WorkQueue.start(with: FakeTaskDriver())
      let light = MatterLight()
      _ = MatterManager(driver: FakeMatterDriver(), accessories: [light, light])
    }
    #expect(result.output.contains("a Matter accessory can only be in the list once"))
  }
}
