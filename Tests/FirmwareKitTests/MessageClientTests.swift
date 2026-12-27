import Testing

@testable import FirmwareKit

extension WorkQueueTests {
  struct MessageClientTests {
    private let tasks = FakeTaskDriver()
    private let network = FakeTCPDriver()
    private let client: MessageClient<TestMessage>
    private let setLight: [UInt8] = [2, 0, 2, 1]

    init() {
      WorkQueue.restart(with: tasks)
      client = MessageClient(driver: network, host: "lamp", port: 4000)
    }

    private func acceptConnection() -> FakeTCPSocket {
      let server = network.sockets[network.sockets.count - 1]
      server.acceptConnection()
      tasks.run(milliseconds: 20)
      return server
    }

    @Test func exchangesMessages() {
      var received: [TestMessage] = []
      client.onReceive { received.append($0) }
      client.onConnect {
        #expect(client.isConnected)
        #expect(client.send(.setLight(true)))
      }
      #expect(!client.send(.setLight(false)))
      client.connect()
      #expect(!client.isConnected)
      let server = acceptConnection()
      server.sendBytes(setLight + [2, 0, 2, 0])
      tasks.run(milliseconds: 40)
      #expect(server.sent == setLight)
      #expect(received == [.setLight(true), .setLight(false)])
    }

    @Test func connectsAgainIfTheServerIsSilent() {
      var log: [String] = []
      client.onConnect { log.append("connected") }
      client.onDisconnect { error, retryIn in log.append("\(error), \(retryIn)") }
      client.connect()
      let server = acceptConnection()
      tasks.run(milliseconds: 30_100)
      #expect(server.isClosed)
      #expect(!client.isConnected)
      #expect(!client.send(.setLight(true)))
      tasks.run(milliseconds: 1000)
      _ = acceptConnection()
      #expect(client.isConnected)
      #expect(log == ["connected", "the connection is lost, 1", "connected"])
    }

    @Test func tellsWhyTheConnectionWasClosed() {
      var error: TCPError?
      client.onDisconnect { reason, _ in error = reason }
      client.connect()
      let server = acceptConnection()
      server.sendBytes([1, 0, 2])
      tasks.run(milliseconds: 40)
      #expect(error == .invalidMessage)
    }

    @Test func disconnectSendsTheLastMessageAndStaysOffline() {
      client.onDisconnect { _, _ in Issue.record("this is not an error") }
      client.onReceive { _ in Issue.record("nothing may arrive after disconnect") }
      client.connect()
      let server = acceptConnection()
      client.send(.setLight(true))
      client.disconnect()
      server.sendBytes(setLight)
      #expect(!client.isConnected)
      #expect(!client.send(.setLight(true)))
      tasks.run(milliseconds: 60_000)
      #expect(server.sent == setLight)
      #expect(server.isClosed)
      #expect(network.sockets.count == 1)
    }

    @Test func canConnectAgainAfterDisconnect() {
      var connections = 0
      client.onConnect { connections += 1 }
      client.connect()
      _ = acceptConnection()
      client.disconnect()
      client.connect()
      _ = acceptConnection()
      #expect(client.isConnected)
      #expect(connections == 2)
    }

    @Test func aStoppedClientLeavesTheMemory() {
      weak var stopped: MessageClient<TestMessage>?
      func start() {
        let client = MessageClient<TestMessage>(driver: network, host: "lamp", port: 4000)
        stopped = client
        client.connect()
      }
      start()
      _ = acceptConnection()
      #expect(stopped?.isConnected == true, "it must stay connected without a variable")
      stopped?.disconnect()
      tasks.run(milliseconds: 100)
      #expect(stopped == nil)
    }
  }
}
