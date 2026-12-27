import FirmwareKit
import Testing

/// Mistakes that must stop the program with a clear message. Each runs in its own process.
struct PackingMistakeTests {
  @Test func aListThatIsTooLong() async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      var writer = ByteWriter()
      writer.write([Bool](repeating: true, count: 65536))
    }
    #expect(result.output.contains("at most 65535 bytes or elements"))
  }

  @Test func aTextThatIsTooLong() async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      var writer = ByteWriter()
      writer.write(String(repeating: "a", count: 65536))
    }
    #expect(result.output.contains("at most 65535 bytes or elements"))
  }
}
