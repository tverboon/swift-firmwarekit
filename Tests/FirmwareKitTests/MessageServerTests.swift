import Testing

@testable import FirmwareKit

extension WorkQueueTests {
  /// Also tests `MessageConnection`, because it works the same for a client.
  struct MessageServerTests {
    private let tasks = FakeTaskDriver()
    private let network = FakeTCPDriver()
    private let server: MessageServer<TestMessage>
    private let setLight: [UInt8] = [2, 0, 2, 1]

    init() {
      WorkQueue.restart(with: tasks)
      server = MessageServer(driver: network, port: 4000, maximumMessageSize: 100)
    }

    private func connectDevice() -> FakeTCPSocket {
      let device = network.port.connectDevice()
      tasks.run(milliseconds: 20)
      return device
    }

    @Test func answersTheSenderOfAMessage() {
      server.onReceive { message, connection in
        #expect(message == .setLight(true))
        connection.send(.setLight(false))
      }
      let first = connectDevice()
      let second = connectDevice()
      second.sendBytes(setLight)
      tasks.run(milliseconds: 40)
      #expect(first.sent == [])
      #expect(second.sent == [2, 0, 2, 0])
    }

    @Test func aMessageCanGoToAllDevices() {
      let devices = [connectDevice(), connectDevice()]
      #expect(server.connections.count == 2)
      #expect(server.send(.setLight(true)))
      tasks.run(milliseconds: 20)
      #expect(devices.allSatisfy { $0.sent == setLight })
    }

    @Test func aMessageThatIsTooLongIsNotSent() {
      var connection: MessageConnection<TestMessage>?
      server.onConnect { connection = $0 }
      let device = connectDevice()
      // 100 bytes: the case, the length of the name, the name and the color.
      let longest = TestMessage.setName(String(repeating: "a", count: 96), color: nil)
      let tooLong = TestMessage.setName(String(repeating: "a", count: 97), color: nil)
      #expect(!server.send(tooLong))
      #expect(connection?.send(tooLong) == false)
      #expect(server.send(longest))
      #expect(connection?.send(longest) == true)
      tasks.run(milliseconds: 20)
      #expect(device.sent.count == 2 * 102)
      #expect(connection?.isOpen == true)
    }

    @Test(arguments: [[1, 0, 2], [101, 0]] as [[UInt8]])
    func anInvalidMessageEndsTheConnection(bytes: [UInt8]) {
      var messages = 0
      var error: TCPError?
      server.onReceive { _, _ in messages += 1 }
      server.onDisconnect { _, reason in error = reason }
      let device = connectDevice()
      device.sendBytes(setLight + bytes + setLight)
      tasks.run(milliseconds: 40)
      #expect(messages == 1)
      #expect(error == .invalidMessage)
      #expect(device.isClosed)
      #expect(server.connections.isEmpty)
    }

    @Test func aMessageFromANewerVersionIsNotAnError() {
      var messages = 0
      server.onReceive { _, _ in messages += 1 }
      let device = connectDevice()
      device.sendBytes([1, 0, 200] + setLight)
      tasks.run(milliseconds: 40)
      #expect(messages == 1)
      #expect(!device.isClosed)
    }

    @Test func aClosedConnectionGetsNoMoreMessages() {
      var messages = 0
      server.onReceive { _, connection in
        messages += 1
        connection.close()
      }
      let device = connectDevice()
      device.sendBytes(setLight + setLight)
      tasks.run(milliseconds: 40)
      #expect(messages == 1)
      #expect(device.isClosed)
    }

    @Test func aSilentDeviceIsDisconnected() {
      var error: TCPError?
      server.onDisconnect { _, reason in error = reason }
      let device = connectDevice()
      tasks.run(milliseconds: 29_900)
      #expect(device.sent == [0, 0, 0, 0], "a heartbeat every 10 seconds")
      #expect(error == nil)
      tasks.run(milliseconds: 200)
      #expect(error == .lost)
      #expect(device.isClosed)
    }

    @Test func aHeartbeatKeepsTheConnectionOpen() {
      server.onReceive { _, _ in Issue.record("a heartbeat is not a message") }
      let device = connectDevice()
      for _ in 0..<100 {
        device.sendBytes(Heartbeat.bytes)
        tasks.run(milliseconds: Heartbeat.interval * 1000)
      }
      #expect(!device.isClosed)
      #expect(server.connections.count == 1)
    }

    /// Its messages wait in the memory, so this must not take the 5 seconds of a normal close.
    @Test func aDeviceWithoutPowerIsForgottenImmediately() {
      var error: TCPError?
      server.onDisconnect { _, reason in error = reason }
      let device = connectDevice()
      device.room = 0
      server.send(.setLight(true))
      tasks.run(milliseconds: 30_020)
      #expect(error == .lost)
      #expect(device.isClosed)
    }

    @Test func aClosedConnectionLeavesTheMemory() {
      weak var closed: MessageConnection<TestMessage>?
      server.onConnect { connection in closed = connection }
      let device = connectDevice()
      #expect(closed != nil)
      device.stop(with: .closed)
      tasks.run(milliseconds: 20)
      #expect(closed == nil)
    }
  }
}
