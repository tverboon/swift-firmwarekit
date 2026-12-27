import Testing

@testable import FirmwareKit

extension WorkQueueTests {
  struct TCPClientTests {
    private let tasks = FakeTaskDriver()
    private let network = FakeTCPDriver()
    private let client: TCPClient

    init() {
      WorkQueue.restart(with: tasks)
      client = TCPClient(driver: network, host: "lamp", port: 4000)
    }

    private var attempts: Int { network.sockets.count }

    private func connect() throws -> (device: FakeTCPSocket, connection: TCPConnection) {
      client.connect()
      let device = try #require(network.sockets.last)
      device.acceptConnection()
      tasks.run(milliseconds: 20)
      return (device, try #require(client.connection))
    }

    @Test func connectsAndUsesTheConnection() throws {
      var received: [UInt8] = []
      client.onConnect { connection in
        connection.onReceive { received += $0 }
        connection.send([1, 2])
      }
      client.connect()
      let device = try #require(network.sockets.first)
      tasks.run(milliseconds: 1000)
      #expect(client.connection == nil)
      #expect(device.sent == [])

      device.acceptConnection()
      device.sendBytes([3])
      tasks.run(milliseconds: 40)
      #expect(client.connection?.address == .test)
      #expect(device.sent == [1, 2])
      #expect(received == [3])
      // Nothing happens anymore if all is well.
      client.connect()
      tasks.run(milliseconds: 60_000)
      #expect(attempts == 1)
    }

    @Test func waitsLongerAfterEachFailure() {
      var pauses: [Int] = []
      client.onDisconnect { error, retryIn in
        #expect(error == .refused)
        pauses.append(retryIn)
      }
      client.connect()
      for _ in 0..<7 {
        network.sockets.last?.stop(with: .refused)
        tasks.run(milliseconds: 20)
        tasks.run(milliseconds: (pauses.last ?? 0) * 1000)
      }
      #expect(pauses == [1, 2, 4, 8, 16, 30, 30])
      #expect(attempts == 8)
      #expect(network.sockets.dropLast().allSatisfy { $0.isClosed })
    }

    @Test func theNetworkCanBeMissing() {
      network.error = .noNetwork
      var errors: [TCPError] = []
      client.onDisconnect { error, _ in errors.append(error) }
      client.connect()
      tasks.run(milliseconds: 1000)
      #expect(errors == [.noNetwork, .noNetwork])
    }

    @Test func anAttemptEndsAfterTenSeconds() {
      var error: TCPError?
      client.onDisconnect { reason, _ in error = reason }
      client.connect()
      tasks.run(milliseconds: 9990)
      #expect(error == nil)
      tasks.run(milliseconds: 10)
      #expect(error == .timedOut)
      #expect(network.sockets[0].isClosed)
    }

    @Test func connectsAgainOneSecondAfterAnError() throws {
      let (device, _) = try connect()
      var log: [String] = []
      client.onDisconnect { error, retryIn in log.append("\(error), \(retryIn)") }
      device.stop(with: .lost)
      tasks.run(milliseconds: 20)
      #expect(client.connection == nil)
      #expect(log == ["the connection is lost, 1"])
      tasks.run(milliseconds: 999)
      #expect(attempts == 1)
      tasks.run(milliseconds: 1)
      #expect(attempts == 2)
    }

    /// Otherwise a full server gets a new attempt from each client every second.
    @Test func waitsLongerIfTheConnectionIsAlwaysClosedQuickly() {
      var pauses: [Int] = []
      client.onDisconnect { _, retryIn in pauses.append(retryIn) }
      client.connect()
      for connectedSeconds in [0, 0, 9, 10, 0] {
        network.sockets.last?.acceptConnection()
        tasks.run(milliseconds: 20 + connectedSeconds * 1000)
        network.sockets.last?.stop(with: .closed)
        tasks.run(milliseconds: 20)
        tasks.run(milliseconds: (pauses.last ?? 0) * 1000)
      }
      #expect(pauses == [1, 2, 4, 1, 1])
    }

    @Test func connectsAgainAfterClosingTheConnectionYourself() throws {
      let (device, connection) = try connect()
      connection.close()
      #expect(client.connection == nil)
      tasks.run(milliseconds: 1000)
      #expect(device.isClosed)
      #expect(attempts == 2)
    }

    @Test func connectSkipsThePause() {
      network.error = .noNetwork
      client.connect()
      tasks.run(milliseconds: 20_000)
      network.error = nil
      #expect(attempts == 0)
      client.connect()
      #expect(attempts == 1)
      // The old timer must be gone.
      tasks.run(milliseconds: 5000)
      #expect(attempts == 1)
    }

    @Test func disconnectSendsTheLastBytesAndStaysOffline() throws {
      let (device, connection) = try connect()
      var isClosed = false
      connection.onClose { _ in isClosed = true }
      client.onDisconnect { _, _ in Issue.record("this is not an error") }
      connection.send([1])
      client.disconnect()
      tasks.run(milliseconds: 60_000)
      #expect(device.sent == [1])
      #expect(device.isClosed)
      #expect(isClosed)
      #expect(attempts == 1)
    }

    @Test func disconnectCanStopAnAttemptOrAPause() {
      client.connect()
      client.disconnect()
      #expect(network.sockets[0].isClosed)
      network.error = .noNetwork
      client.connect()
      client.disconnect()
      network.error = nil
      tasks.run(milliseconds: 60_000)
      #expect(attempts == 1)
    }

    @Test func canReconnectWhileTheOldConnectionCloses() throws {
      let old = try connect()
      old.device.room = 0
      old.connection.send([1])
      client.disconnect()
      let new = try connect()
      #expect(!old.device.isClosed)
      old.device.room = 1
      tasks.run(milliseconds: 20)
      #expect(old.device.isClosed)
      #expect(client.connection === new.connection)
      tasks.run(milliseconds: 60_000)
      #expect(attempts == 2)
    }

    @Test func anAddressThatIsFoundTooLateIsIgnored() {
      network.findsAddressImmediately = false
      client.connect()
      client.disconnect()
      client.connect()
      #expect(network.searches == 2)
      network.answerSearch(.success(.test))
      #expect(attempts == 0)
      network.answerSearch(.success(.test))
      #expect(attempts == 1)
    }

    @Test func anUnknownNameIsTriedAgain() {
      network.findsAddressImmediately = false
      var error: TCPError?
      client.onDisconnect { reason, _ in error = reason }
      client.connect()
      network.answerSearch(.failure(.unknownHost))
      #expect(error == .unknownHost)
      tasks.run(milliseconds: 1000)
      #expect(network.searches == 2)
    }

    @Test func aStoppedClientLeavesTheMemory() {
      weak var stopped: TCPClient?
      func start() {
        let client = TCPClient(driver: network, host: "lamp", port: 4000)
        stopped = client
        client.onConnect { connection in
          connection.onReceive { connection.send($0) }
        }
        client.connect()
      }
      start()
      network.sockets[0].acceptConnection()
      tasks.run(milliseconds: 100)
      #expect(stopped?.connection != nil, "it must stay connected without a variable")
      stopped?.disconnect()
      tasks.run(milliseconds: 100)
      #expect(stopped == nil)
    }

    @Test func theClosureCanStopTheClient() {
      network.error = .noNetwork
      var failures = 0
      client.onDisconnect { _, _ in
        failures += 1
        client.disconnect()
      }
      client.connect()
      tasks.run(milliseconds: 60_000)
      #expect(failures == 1)
    }
  }
}
