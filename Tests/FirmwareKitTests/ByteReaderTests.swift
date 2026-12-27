import FirmwareKit
import Testing

struct ByteReaderTests {
  private static let messages: [TestMessage] = [
    .reading(.init(temperature: -3.25, uptime: 70_000)),
    .setLight(false),
    .setName("Tuin 🌱", color: .green),
    .history([.init(temperature: 1, uptime: 2), .init(temperature: 3, uptime: 4)]),
  ]

  private func pack(_ message: TestMessage) -> [UInt8] {
    var writer = ByteWriter()
    writer.write(message)
    return writer.bytes
  }

  @Test func readsValuesInTheOrderOfTheWriter() throws {
    var writer = ByteWriter()
    for message in Self.messages { writer.write(message) }

    var reader = ByteReader(writer.bytes)
    for message in Self.messages {
      #expect(!reader.isAtEnd)
      #expect(try reader.read(TestMessage.self) == message)
    }
    #expect(reader.isAtEnd)
  }

  @Test(arguments: messages)
  func everyMissingByteIsNoticed(message: TestMessage) {
    let bytes = pack(message)
    for count in 0..<bytes.count {
      var reader = ByteReader(Array(bytes.prefix(count)))
      #expect(throws: UnpackError.tooShort) { try reader.read(TestMessage.self) }
    }
  }

  @Test func bytesWithoutALengthAreCopied() throws {
    var writer = ByteWriter()
    writer.writeBytes([1, 2, 3])
    writer.write(UInt8(4))
    #expect(writer.bytes == [1, 2, 3, 4])

    var reader = ByteReader(writer.bytes)
    #expect(try reader.readBytes(count: 3) == [1, 2, 3])
    #expect(throws: UnpackError.tooShort) { try reader.readBytes(count: 2) }
    #expect(throws: UnpackError.tooShort) { try reader.readBytes(count: -1) }
    #expect(throws: UnpackError.tooShort) { try reader.readBytes(count: .max) }
    #expect(try reader.readBytes(count: 1) == [4])
    #expect(try reader.readBytes(count: 0) == [])
    #expect(reader.isAtEnd)
  }

  @Test func aLengthCanPromiseMoreThanThereIs() {
    var list = ByteReader([0xFF, 0xFF, 1, 2, 3])
    #expect(throws: UnpackError.tooShort) { try list.read([UInt32].self) }
    var text = ByteReader([0xFF, 0xFF, 0x41])
    #expect(throws: UnpackError.tooShort) { try text.read(String.self) }
  }

  /// If random bytes are a valid message, writing it must give the same bytes again.
  @Test func randomBytesNeverStopTheProgram() throws {
    var random = SeededRandom(seed: 1)
    var valid = 0
    for _ in 0..<50_000 {
      var bytes = (0..<Int.random(in: 0...20, using: &random)).map { _ in
        // Mostly low numbers, so that many lengths and cases are valid.
        UInt8.random(in: Bool.random(using: &random) ? 0...4 : 0...255, using: &random)
      }
      var reader = ByteReader(bytes)
      guard let message = try? reader.read(TestMessage.self) else { continue }
      valid += 1
      var rest = 0
      while (try? reader.read(UInt8.self)) != nil { rest += 1 }
      bytes.removeLast(rest)
      try #require(pack(message) == bytes)
    }
    #expect(valid > 1000)
  }
}
