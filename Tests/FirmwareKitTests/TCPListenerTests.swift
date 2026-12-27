import Testing

@testable import FirmwareKit

extension WorkQueueTests {
  /// Also tests `TCPConnection`, because it works the same for a client.
  struct TCPListenerTests {
    private let tasks = FakeTaskDriver()
    private let network = FakeTCPDriver()
    private let listener: TCPListener

    init() {
      WorkQueue.restart(with: tasks)
      listener = TCPListener(driver: network, port: 4000, maximumConnections: 2)
    }

    /// Lets a device connect, and returns both sides.
    private func connect() throws -> (device: FakeTCPSocket, connection: TCPConnection) {
      var accepted: TCPConnection?
      listener.onConnect { accepted = $0 }
      let device = network.port.connectDevice()
      tasks.run(milliseconds: 20)
      return (device, try #require(accepted))
    }

    @Test func anEchoServerNeedsFewLines() {
      listener.onConnect { connection in
        connection.onReceive { connection.send($0) }
      }
      #expect(network.listeningPorts == [4000])
      let device = network.port.connectDevice()
      device.sendBytes([1, 2, 3])
      tasks.run(milliseconds: 40)
      #expect(device.sent == [1, 2, 3])
      device.sendBytes([4])
      tasks.run(milliseconds: 20)
      #expect(device.sent == [1, 2, 3, 4])
    }

    @Test func manyBytesArriveInOrder() throws {
      let (device, connection) = try connect()
      let bytes = (0..<100_000).map { UInt8(truncatingIfNeeded: $0 / 7) }
      var received: [UInt8] = []
      var longest = 0
      connection.onReceive { part in
        received += part
        longest = max(longest, part.count)
      }
      device.sendBytes(bytes)
      tasks.run(milliseconds: 20)
      #expect(received.count == 6 * 1024, "the main task is blocked for too long")
      tasks.run(milliseconds: 400)
      #expect(received == bytes)
      #expect(longest == 1024)
    }

    @Test func aSlowDeviceGetsEverythingInOrder() throws {
      let (device, connection) = try connect()
      device.room = 0
      let bytes = (0..<8000).map { UInt8(truncatingIfNeeded: $0) }
      #expect(connection.send(bytes))
      for _ in 0..<100 {
        device.room = 90
        tasks.run(milliseconds: 20)
      }
      #expect(device.sent == bytes)
    }

    @Test func sendRefusesAllBytesIfTheDeviceIsTooSlow() throws {
      let (device, connection) = try connect()
      device.room = 100
      #expect(connection.send([UInt8](repeating: 1, count: 9000)))
      tasks.run(milliseconds: 20)
      #expect(!connection.send([2]))
      device.room = .max
      tasks.run(milliseconds: 20)
      #expect(connection.send([3]))
      tasks.run(milliseconds: 1)
      #expect(device.sent == [UInt8](repeating: 1, count: 9000) + [3])
    }

    @Test func theDeviceCanCloseTheConnection() throws {
      let (device, connection) = try connect()
      var log: [String] = []
      connection.onReceive { log.append("\($0)") }
      connection.onClose { log.append("\($0)") }
      device.sendBytes([1, 2])
      device.stop(with: .closed)
      tasks.run(milliseconds: 100)
      #expect(log == ["[1, 2]", "the connection is closed"])
      #expect(device.isClosed)
      #expect(!connection.isOpen)
      #expect(!connection.send([1]))
      #expect(listener.connections.isEmpty)
    }

    @Test func aLostConnectionHasAnError() throws {
      let (device, connection) = try connect()
      var error: TCPError?
      connection.onClose { error = $0 }
      device.stop(with: .lost)
      tasks.run(milliseconds: 20)
      #expect(error == .lost)
      #expect(device.isClosed)
    }

    @Test func aDeviceThatStopsSendingStillGetsItsAnswer() throws {
      let (device, connection) = try connect()
      connection.onReceive { connection.send($0 + [9]) }
      device.sendBytes([1])
      device.stop(with: .closed)
      tasks.run(milliseconds: 20)
      #expect(device.sent == [1, 9])
      #expect(device.isClosed)
    }

    @Test func closeWaitsUntilEverythingIsSent() throws {
      let (device, connection) = try connect()
      var isClosed = false
      connection.onReceive { _ in Issue.record("nothing may arrive after close") }
      connection.onClose { _ in isClosed = true }
      device.room = 1
      connection.send([1, 2, 3])
      connection.close()
      #expect(!connection.isOpen)
      #expect(!connection.send([4]))
      device.sendBytes([5])
      tasks.run(milliseconds: 100)
      #expect(!isClosed)
      #expect(listener.connections.isEmpty)

      device.room = 2
      tasks.run(milliseconds: 20)
      #expect(device.sent == [1, 2, 3])
      #expect(isClosed)
      #expect(device.isClosed)
    }

    @Test func closeWaitsNoLongerThanFiveSeconds() throws {
      let (device, connection) = try connect()
      device.room = 0
      connection.send([1])
      connection.close()
      tasks.run(milliseconds: 4990)
      #expect(!device.isClosed)
      tasks.run(milliseconds: 10)
      #expect(device.isClosed)
      // The timers are gone too.
      tasks.run(milliseconds: 60_000)
    }

    @Test func onCloseNeverRunsInsideYourOwnCall() throws {
      let (device, connection) = try connect()
      var isClosed = false
      connection.onClose { _ in isClosed = true }
      connection.close()
      connection.close()
      #expect(!isClosed)
      tasks.run(milliseconds: 1)
      #expect(isClosed)
      #expect(device.isClosed)
    }

    @Test func tooManyDevicesAreRefused() throws {
      let first = try connect()
      let second = try connect()
      #expect(listener.connections.count == 2)
      listener.onConnect { _ in Issue.record("there is no room") }
      let third = network.port.connectDevice()
      tasks.run(milliseconds: 20)
      #expect(third.isClosed)
      #expect(!first.device.isClosed && !second.device.isClosed)

      first.connection.close()
      tasks.run(milliseconds: 20)
      #expect(!(try connect()).device.isClosed)
    }

    @Test func aClosedListenerKeepsItsConnections() throws {
      let (device, connection) = try connect()
      connection.onReceive { connection.send($0) }
      listener.close()
      listener.close()
      #expect(network.port.isClosed)
      device.sendBytes([1])
      tasks.run(milliseconds: 40)
      #expect(device.sent == [1])
    }

    @Test func theListenerCanCloseInsideItsOwnClosure() {
      var connections = 0
      listener.onConnect { _ in
        connections += 1
        listener.close()
      }
      _ = network.port.connectDevice()
      _ = network.port.connectDevice()
      tasks.run(milliseconds: 100)
      #expect(connections == 1)
    }

    @Test func aConnectionThatYouCloseLeavesTheMemory() {
      weak var closed: TCPConnection?
      listener.onConnect { connection in
        closed = connection
        connection.close()
      }
      _ = network.port.connectDevice()
      tasks.run(milliseconds: 100)
      #expect(closed == nil)
    }

    @Test func aConnectionThatTheDeviceClosesLeavesTheMemory() {
      weak var closed: TCPConnection?
      listener.onConnect { connection in
        closed = connection
        connection.onReceive { connection.send($0) }
        connection.onClose { _ in _ = connection.address }
      }
      let device = network.port.connectDevice()
      tasks.run(milliseconds: 40)
      #expect(closed != nil, "it must stay open without a variable")
      device.stop(with: .closed)
      tasks.run(milliseconds: 40)
      #expect(closed == nil)
    }
  }
}
