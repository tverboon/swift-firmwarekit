import Testing

@testable import FirmwareKit

struct WiFiManagerTests {
  // MARK: - Connecting

  @Test func waitsUntilTheRadioIsReady() {
    let wifi = FakeWiFi(isReady: false)
    wifi.manager.connect(to: .home)
    #expect(wifi.driver.attempts.isEmpty)

    wifi.driver.becomeReady()
    wifi.driver.succeed()
    #expect(wifi.events == [.connecting(attempt: 1), .connected(.test)])
  }

  @Test func staysOfflineUntilItGetsANetwork() {
    let wifi = FakeWiFi()
    wifi.manager.disconnect()
    wifi.skip(seconds: 100)
    #expect(wifi.driver.attempts.isEmpty)
    #expect(wifi.events.isEmpty)
  }

  // MARK: - Trying again

  @Test func waitsLongerAfterEachFailure() {
    let wifi = FakeWiFi()
    wifi.manager.connect(to: .home)
    for (index, pause) in [1, 2, 4, 8, 16, 30, 30].enumerated() {
      wifi.driver.drop()
      #expect(wifi.events.last == .disconnected(.networkNotFound, retryIn: pause))
      wifi.skip(seconds: Double(pause) - 0.001)
      #expect(wifi.driver.attempts.count == index + 1, "too early after \(pause) s")
      wifi.skip(seconds: 0.001)
      #expect(wifi.events.last == .connecting(attempt: index + 2))
    }
  }

  @Test func reconnectsAfterALostConnection() {
    let wifi = FakeWiFi()
    wifi.manager.connect(to: .home)
    for _ in 0..<3 {
      wifi.driver.drop()
      wifi.skip(seconds: 30)
    }
    wifi.driver.succeed()

    // The pauses start again, because it was connected.
    wifi.driver.drop(.signalLost)
    #expect(wifi.events.last == .disconnected(.signalLost, retryIn: 1))
    wifi.skip(seconds: 1)
    #expect(wifi.events.last == .connecting(attempt: 1))
    wifi.driver.succeed()
    #expect(wifi.events.last == .connected(.test))
  }

  @Test func triesAgainIfTheRadioRefusesAnAttempt() {
    let wifi = FakeWiFi()
    wifi.driver.nextError = .other(code: 1)
    wifi.manager.connect(to: .home)
    #expect(wifi.events == [.disconnected(.other(code: 1), retryIn: 1)])
    wifi.skip(seconds: 1)
    #expect(wifi.events.last == .connecting(attempt: 2))
  }

  // MARK: - Refused by the router

  @Test func triesAgainImmediatelyIfTheFirstAttemptIsRefused() {
    let wifi = FakeWiFi()
    wifi.manager.connect(to: .home)
    wifi.driver.drop(.refused)
    #expect(wifi.events.last == .disconnected(.refused, retryIn: 0))
    wifi.skip(seconds: 0)
    #expect(wifi.events.last == .connecting(attempt: 2))
    wifi.driver.succeed()
    #expect(wifi.events.last == .connected(.test))
  }

  @Test func waitsIfItIsRefusedAgain() {
    let wifi = FakeWiFi()
    wifi.manager.connect(to: .home)
    for (index, pause) in [0, 1, 2, 4, 8, 16, 30, 30].enumerated() {
      wifi.driver.drop(.refused)
      #expect(wifi.events.last == .disconnected(.refused, retryIn: pause))
      wifi.skip(seconds: Double(pause))
      #expect(wifi.driver.attempts.count == index + 2)
    }
  }

  @Test func waitsIfALaterAttemptIsRefused() {
    let wifi = FakeWiFi()
    wifi.manager.connect(to: .home)
    wifi.driver.drop(.networkNotFound)
    wifi.skip(seconds: 1)
    wifi.driver.drop(.refused)
    #expect(wifi.events.last == .disconnected(.refused, retryIn: 2))
  }

  /// Otherwise, a router that accepts the board and then removes it gets one attempt after another.
  @Test func waitsIfTheRouterEndsAWorkingConnection() {
    let wifi = FakeWiFi()
    wifi.manager.connect(to: .home)
    wifi.driver.succeed()
    wifi.driver.drop(.refused)
    #expect(wifi.events.last == .disconnected(.refused, retryIn: 1))
  }

  @Test func canSkipThePauseAgainAfterAConnection() {
    let wifi = FakeWiFi()
    wifi.manager.connect(to: .home)
    wifi.driver.drop(.refused)
    wifi.skip(seconds: 0)
    wifi.driver.succeed()

    wifi.driver.drop(.signalLost)
    wifi.skip(seconds: 1)
    #expect(wifi.events.last == .connecting(attempt: 1))
    wifi.driver.drop(.refused)
    #expect(wifi.events.last == .disconnected(.refused, retryIn: 0))
    wifi.skip(seconds: 0)
    wifi.driver.drop()
    #expect(wifi.events.last == .disconnected(.networkNotFound, retryIn: 1))
  }

  @Test func startsAgainWithTheFirstPauseOnAnotherNetwork() {
    let wifi = FakeWiFi()
    wifi.manager.connect(to: .home)
    wifi.driver.drop(.refused)
    wifi.manager.connect(to: .work)
    for pause in [1, 2, 4] {
      wifi.driver.drop()
      #expect(wifi.events.last == .disconnected(.networkNotFound, retryIn: pause))
      wifi.skip(seconds: Double(pause))
    }
  }

  @Test func disconnectAlsoStopsAnImmediateRetry() {
    let wifi = FakeWiFi()
    wifi.manager.connect(to: .home)
    wifi.driver.drop(.refused)
    wifi.manager.disconnect()
    wifi.skip(seconds: 100)
    #expect(wifi.driver.attempts == ["home"])
    #expect(wifi.events.last == .stopped)
  }

  // MARK: - Switching networks

  @Test func leavesTheOldNetworkFirst() {
    let wifi = FakeWiFi()
    wifi.manager.connect(to: .home)
    wifi.driver.succeed()

    wifi.manager.connect(to: .work)
    #expect(wifi.driver.state == .disconnecting)
    #expect(wifi.driver.attempts == ["home"])
    wifi.driver.drop()
    #expect(wifi.driver.attempts == ["home", "work"])
    // Leaving on purpose is not a failure.
    #expect(wifi.events == [.connecting(attempt: 1), .connected(.test), .connecting(attempt: 1)])
  }

  @Test func switchesImmediatelyDuringAPause() {
    let wifi = FakeWiFi()
    wifi.manager.connect(to: .home)
    wifi.driver.drop()
    wifi.manager.connect(to: .work)
    #expect(wifi.driver.attempts == ["home", "work"])
    // The old pause must not start another attempt.
    wifi.skip(seconds: 100)
    #expect(wifi.driver.attempts == ["home", "work"])
  }

  @Test func usesOnlyTheLastNetwork() {
    let wifi = FakeWiFi()
    wifi.manager.connect(to: .home)
    wifi.manager.connect(to: .work)
    wifi.manager.connect(to: .home)
    wifi.manager.connect(to: .work)
    wifi.driver.drop()
    #expect(wifi.driver.attempts == ["home", "work"])
  }

  @Test func ignoresAnAddressOfTheOldNetwork() {
    let wifi = FakeWiFi()
    wifi.manager.connect(to: .home)
    wifi.manager.connect(to: .work)
    wifi.driver.sendLateAddress()
    #expect(wifi.events == [.connecting(attempt: 1)])
  }

  // MARK: - Stopping

  @Test func staysOfflineAfterDisconnect() {
    let wifi = FakeWiFi()
    wifi.manager.connect(to: .home)
    wifi.driver.succeed()
    wifi.manager.disconnect()
    wifi.manager.disconnect()
    wifi.driver.drop()
    wifi.skip(seconds: 100)
    #expect(wifi.driver.attempts == ["home"])
    #expect(wifi.events == [.connecting(attempt: 1), .connected(.test), .stopped])
  }

  @Test func disconnectAlsoStopsThePause() {
    let wifi = FakeWiFi()
    wifi.manager.connect(to: .home)
    wifi.driver.drop()
    wifi.manager.disconnect()
    wifi.skip(seconds: 100)
    #expect(wifi.driver.attempts == ["home"])
  }

  @Test func ignoresAnExtraReportAfterStopping() {
    let wifi = FakeWiFi()
    wifi.manager.connect(to: .home)
    wifi.manager.disconnect()
    wifi.driver.drop()
    wifi.driver.drop()
    #expect(wifi.events == [.connecting(attempt: 1), .stopped])
  }

  @Test func canConnectAgainWhileLeaving() {
    let wifi = FakeWiFi()
    wifi.manager.connect(to: .home)
    wifi.manager.disconnect()
    wifi.manager.connect(to: .work)
    wifi.driver.drop()
    #expect(wifi.driver.attempts == ["home", "work"])
    #expect(wifi.events == [.connecting(attempt: 1), .stopped, .connecting(attempt: 1)])
  }

  // MARK: - Calls inside the closure

  @Test func canSwitchInsideTheClosure() {
    let wifi = FakeWiFi()
    wifi.onEvent = { [unowned wifi] event in
      if case .disconnected = event { wifi.manager.connect(to: .work) }
    }
    wifi.manager.connect(to: .home)
    wifi.driver.drop()
    #expect(wifi.driver.attempts == ["home", "work"])
    wifi.skip(seconds: 100)
    #expect(wifi.driver.attempts == ["home", "work"])
  }

  @Test func canStopInsideTheClosure() {
    let wifi = FakeWiFi()
    wifi.onEvent = { [unowned wifi] event in
      if case .connecting = event { wifi.manager.disconnect() }
    }
    wifi.manager.connect(to: .home)
    #expect(wifi.driver.state == .disconnecting)
    wifi.driver.drop()
    wifi.skip(seconds: 100)
    #expect(wifi.driver.attempts == ["home"])
    #expect(wifi.events == [.connecting(attempt: 1), .stopped])
  }

  // MARK: - Everything together

  /// Does 300 random things, and then checks that the manager still does what we asked last.
  /// If it fails, the same seed gives the same steps again.
  @Test(arguments: 0..<200)
  func neverGetsStuck(seed: UInt64) {
    var random = SeededRandom(seed: seed)
    let wifi = FakeWiFi(isReady: false)
    var wanted: WiFiNetwork?

    func askSomething() {
      wanted = [.home, .work, nil].randomElement(using: &random)!
      if let wanted { wifi.manager.connect(to: wanted) } else { wifi.manager.disconnect() }
    }

    // Real programs also call the manager inside its closure.
    wifi.onEvent = { _ in
      if Int.random(in: 0..<4, using: &random) == 0 { askSomething() }
    }
    for _ in 0..<300 {
      switch Int.random(in: 0..<10, using: &random) {
      case 0...2: askSomething()
      case 3: wifi.skip(seconds: Double.random(in: 0...40, using: &random))
      case 4 where wifi.driver.state == .disconnecting: wifi.driver.sendLateAddress()
      case 5: wifi.driver.nextError = .other(code: 1)
      default:
        let failure: WiFiDisconnectReason = Bool.random(using: &random) ? .refused : .networkNotFound
        wifi.driver.takeAStep(isLucky: Bool.random(using: &random), failure: failure)
      }
    }
    wifi.onEvent = { _ in }

    // From now on, everything works.
    wifi.driver.nextError = nil
    for _ in 0..<3 {
      wifi.driver.takeAStep(isLucky: true)
      wifi.skip(seconds: 30)
    }
    if let wanted {
      #expect(wifi.driver.state == .connected)
      #expect(wifi.driver.attempts.last == wanted.ssid)
      #expect(wifi.events.last == .connected(.test))
    } else {
      #expect(wifi.driver.state == .idle)
      #expect(wifi.events.last == .stopped || wifi.events.isEmpty)
    }
  }

  // MARK: - Mistakes in the program

  @Test(arguments: [(1, 8), (32, 63)])
  func acceptsTheLimits(nameLength: Int, passwordLength: Int) {
    let wifi = FakeWiFi()
    wifi.manager.connect(to: .withLengths(nameLength, passwordLength))
    #expect(wifi.driver.attempts.count == 1)
  }

  /// The test runs this in another process, because the program must stop.
  @Test(arguments: [(0, 8), (33, 8), (1, 7), (1, 64)])
  func stopsAtAnInvalidNetwork(nameLength: Int, passwordLength: Int) async {
    await #expect(processExitsWith: .failure) { [nameLength, passwordLength] in
      let wifi = FakeWiFi()
      wifi.manager.connect(to: .withLengths(nameLength, passwordLength))
      withExtendedLifetime(wifi) {}
    }
  }
}

extension WiFiNetwork {
  fileprivate static func withLengths(_ name: Int, _ password: Int) -> WiFiNetwork {
    WiFiNetwork(ssid: String(repeating: "n", count: name), password: String(repeating: "p", count: password))
  }
}

extension FakeWiFiDriver {
  /// Reports what a real radio could report now.
  fileprivate func takeAStep(isLucky: Bool, failure: WiFiDisconnectReason = .networkNotFound) {
    switch state {
    case .off: becomeReady()
    case .idle: break
    case .connecting: if isLucky { succeed() } else { drop(failure) }
    case .connected: if !isLucky { drop(.signalLost) }
    case .disconnecting: drop()
    }
  }
}
