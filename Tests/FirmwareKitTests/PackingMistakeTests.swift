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

  @Test func aMessageThatIsTooLong() async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      var writer = ByteWriter()
      // With the length of the list, this is one byte too many.
      writer.writeMessage([Bool](repeating: true, count: 65534))
    }
    #expect(result.output.contains("a message must have 1 to 65535 bytes"))
  }

  @Test func aMessageWithoutBytes() async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      struct Nothing: Packable {
        init() {}
        init(from reader: inout ByteReader) throws(UnpackError) {}
        func pack(into writer: inout ByteWriter) {}
      }
      var writer = ByteWriter()
      writer.writeMessage(Nothing())
    }
    #expect(result.output.contains("a message must have 1 to 65535 bytes"))
  }

  @Test(arguments: [0, 65536])
  func aWrongMaximumSize(size: Int) async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      [size = size as Int] in
      _ = MessageReader<Bool>(maximumSize: size)
    }
    #expect(result.output.contains("the maximum size of a message must be 1 to 65535 bytes"))
  }

  @Test func aTextThatIsTooLong() async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      var writer = ByteWriter()
      writer.write(String(repeating: "a", count: 65536))
    }
    #expect(result.output.contains("at most 65535 bytes or elements"))
  }
}
