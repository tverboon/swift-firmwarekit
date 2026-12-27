import FirmwareKit
import Testing

struct MessageReaderTests {
  private static let messages: [TestMessage] = [
    .setLight(true),
    .reading(.init(temperature: 21.5, uptime: 3600)),
    .setName("Tuin 🌱", color: .green),
    .history([.init(temperature: 1, uptime: 2), .init(temperature: 3, uptime: 4)]),
    .setLight(false),
  ]
  private static let setLight: [UInt8] = [2, 0, 2, 1]

  private var stream: [UInt8] {
    var writer = ByteWriter()
    for message in Self.messages { writer.writeMessage(message) }
    return writer.bytes
  }

  private func readAll(_ reader: inout MessageReader<TestMessage>) throws -> [TestMessage] {
    var messages: [TestMessage] = []
    while let message = try reader.next() { messages.append(message) }
    return messages
  }

  @Test func theLengthIsInFrontOfTheMessage() {
    var writer = ByteWriter()
    writer.writeMessage(TestMessage.setLight(true))
    writer.writeMessage(TestMessage.reading(.init(temperature: 21.5, uptime: 3600)))
    #expect(writer.bytes == Self.setLight + [9, 0, 1, 0, 0, 0xAC, 0x41, 0x10, 0x0E, 0, 0])
  }

  @Test func readsSeveralMessagesAtOnce() throws {
    var reader = MessageReader<TestMessage>()
    #expect(try reader.next() == nil)
    reader.add(stream)
    #expect(try readAll(&reader) == Self.messages)
    #expect(try reader.next() == nil)
  }

  @Test func theStreamCanBeSplitAnywhere() throws {
    let stream = stream
    for first in 0...stream.count {
      for second in first...stream.count {
        var reader = MessageReader<TestMessage>()
        var messages: [TestMessage] = []
        for part in [stream[..<first], stream[first..<second], stream[second...]] {
          reader.add(part)
          messages += try readAll(&reader)
        }
        try #require(messages == Self.messages, "split at \(first) and \(second)")
      }
    }
  }

  @Test func bytesCanArriveOneByOne() throws {
    var reader = MessageReader<TestMessage>()
    var messages: [TestMessage] = []
    for byte in stream {
      reader.add([byte])
      messages += try readAll(&reader)
    }
    #expect(messages == Self.messages)
  }

  @Test func theLongestMessageFits() throws {
    let list = [Bool](repeating: true, count: 98)
    var writer = ByteWriter()
    writer.writeMessage(list)

    var reader = MessageReader<[Bool]>(maximumSize: 100)
    reader.add(writer.bytes)
    #expect(try reader.next() == list)

    var smaller = MessageReader<[Bool]>(maximumSize: 99)
    smaller.add(writer.bytes)
    #expect(throws: MessageError.tooLong) { try smaller.next() }
  }

  @Test func aLengthThatIsTooLongIsRefusedImmediately() {
    var reader = MessageReader<TestMessage>()
    reader.add([0x01, 0x04])  // 1025 bytes, but none of them have arrived.
    #expect(throws: MessageError.tooLong) { try reader.next() }
    // It does not know where the next message starts, so it cannot continue.
    reader.add(Self.setLight)
    #expect(throws: MessageError.tooLong) { try reader.next() }
  }

  /// The second one has a known case, but an unknown color.
  @Test(arguments: [[3, 0, 200, 1, 2], [5, 0, 3, 0, 0, 1, 9]] as [[UInt8]])
  func aMessageFromANewerVersionIsSkipped(bytes: [UInt8]) throws {
    var reader = MessageReader<TestMessage>()
    reader.add(bytes + bytes + Self.setLight)
    #expect(try reader.next() == .setLight(true))
    #expect(try reader.next() == nil)
  }

  @Test func heartbeatsAreSkipped() throws {
    var reader = MessageReader<TestMessage>()
    reader.add(Heartbeat.bytes + Heartbeat.bytes + Self.setLight + Heartbeat.bytes)
    #expect(try reader.next() == .setLight(true))
    #expect(try reader.next() == nil)
  }

  /// Too short, too long, and with a wrong value.
  @Test(arguments: [[1, 0, 2], [3, 0, 2, 1, 0], [2, 0, 2, 7]] as [[UInt8]])
  func continuesAfterInvalidContent(bytes: [UInt8]) throws {
    var reader = MessageReader<TestMessage>()
    reader.add(bytes + Self.setLight)
    #expect(throws: MessageError.invalidContent) { try reader.next() }
    #expect(try reader.next() == .setLight(true))
  }

  @Test func damagedStreamsNeverStopTheProgram() {
    var random = SeededRandom(seed: 2)
    var messages = 0
    var errors: [MessageError: Int] = [:]
    for _ in 0..<5_000 {
      var bytes = stream
      for _ in 0..<Int.random(in: 1...3, using: &random) {
        bytes[Int.random(in: 0..<bytes.count, using: &random)] = UInt8.random(in: 0...255, using: &random)
      }
      var reader = MessageReader<TestMessage>()
      connection: while !bytes.isEmpty {
        let count = min(bytes.count, Int.random(in: 1...20, using: &random))
        reader.add(bytes.prefix(count))
        bytes.removeFirst(count)
        while true {
          do throws(MessageError) {
            guard try reader.next() != nil else { break }
            messages += 1
          } catch {
            errors[error, default: 0] += 1
            if error == .tooLong { break connection }
          }
        }
      }
    }
    // Otherwise this test does not reach all of the code.
    #expect(messages > 1000)
    #expect(errors[.tooLong, default: 0] > 100)
    #expect(errors[.invalidContent, default: 0] > 100)
  }
}
