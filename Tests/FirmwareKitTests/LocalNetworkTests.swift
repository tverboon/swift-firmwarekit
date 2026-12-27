import Testing

@testable import FirmwareKit

struct LocalNetworkTests {
  let driver = FakeLocalNetworkDriver()

  @Test func addsTheCodeOfTheBoard() {
    let network = LocalNetwork(driver: driver, name: "lamp")
    #expect(network.name == "lamp-3fa2")
    #expect(network.host == "lamp-3fa2.local")
    #expect(driver.startedNames == ["lamp-3fa2"])
  }

  @Test func canUseExactlyTheName() {
    let network = LocalNetwork(driver: driver, name: "lamp", addsCode: false)
    #expect(network.host == "lamp.local")
    #expect(driver.startedNames == ["lamp"])
  }

  @Test func offersAService() {
    LocalNetwork(driver: driver, name: "lamp").offer("_lamp._tcp", port: 4000)
    #expect(driver.offers == ["_lamp._tcp 4000"])
  }

  @Test func reportsANewName() {
    let network = LocalNetwork(driver: driver, name: "lamp", addsCode: false)
    var names: [String] = []
    network.onNameChange { names.append($0) }
    driver.changeName(to: "lamp")
    #expect(names.isEmpty)
    driver.changeName(to: "lamp-2")
    #expect(names == ["lamp-2"])
    #expect(network.host == "lamp-2.local")
  }

  @Test func givesTheCompleteListAfterEachChange() {
    let lists = search()
    driver.report([.found("kitchen"), .found("garden")])
    driver.report([.found("hall")])
    driver.report([.gone("garden")])
    #expect(lists.names == [["kitchen", "garden"], ["kitchen", "garden", "hall"], ["kitchen", "hall"]])
  }

  @Test func reportsNothingIfTheListIsTheSame() {
    let lists = search()
    driver.report([.found("kitchen")])
    driver.report([.found("kitchen")])
    driver.report([.gone("garden")])
    driver.report([])
    #expect(lists.names == [["kitchen"]])
  }

  @Test func replacesADeviceWithANewAddressOrPort() {
    let lists = search()
    driver.report([.found("kitchen", port: 4000)])
    driver.report([.found("kitchen", port: 5000)])
    driver.report([.found("kitchen", address: NetworkAddress(rawValue: 1), port: 5000)])
    #expect(lists.names == [["kitchen"], ["kitchen"], ["kitchen"]])
    #expect(lists.all.last?.first?.port == 5000)
    #expect(lists.all.last?.first?.address == NetworkAddress(rawValue: 1))
  }

  @Test func doesNotFindItself() {
    let lists = search()
    driver.report([.found("lamp-3fa2")])
    #expect(lists.names.isEmpty)
    driver.report([.found("lamp-3fa2"), .found("lamp-77b0")])
    #expect(lists.names == [["lamp-77b0"]])
  }

  @Test func keepsSearchesApart() {
    let network = LocalNetwork(driver: driver, name: "lamp")
    var lamps: [String] = []
    var doors: [String] = []
    network.search("_lamp._tcp") { lamps = $0.map(\.name) }
    network.search("_door._tcp") { doors = $0.map(\.name) }
    driver.report([.found("kitchen")], toSearch: 0)
    driver.report([.found("garage")], toSearch: 1)
    #expect(driver.searches == ["_lamp._tcp", "_door._tcp"])
    #expect(lamps == ["kitchen"])
    #expect(doors == ["garage"])
  }

  @Test(arguments: ["lamp", "Lamp-2", "4", "a-b-c", String(repeating: "a", count: 50)])
  func allowsAName(_ name: String) { #expect(NetworkName.isValid(name.utf8, maximumLength: 50)) }

  @Test(arguments: ["", "-", "-lamp", "lamp-", "my lamp", "lamp.local", "lämp", String(repeating: "a", count: 51)])
  func refusesAName(_ name: String) { #expect(!NetworkName.isValid(name.utf8, maximumLength: 50)) }

  @Test func splitsAServiceType() {
    let type: LocalServiceType = "_my-lamp._udp"
    #expect(type.name == "_my-lamp")
    #expect(type.transport == "_udp")
    #expect("\(type)" == "_my-lamp._udp")
  }

  @Test func devicesAreEqualIfEverythingIsTheSame() {
    let address = NetworkAddress(rawValue: 7)
    let device = LocalDevice(name: "a", host: "a.local", address: address, port: 1)
    #expect(device == LocalDevice(name: "a", host: "a.local", address: address, port: 1))
    #expect(device != LocalDevice(name: "b", host: "a.local", address: address, port: 1))
    #expect(device != LocalDevice(name: "a", host: "b.local", address: address, port: 1))
    #expect(device != LocalDevice(name: "a", host: "a.local", address: NetworkAddress(rawValue: 8), port: 1))
    #expect(device != LocalDevice(name: "a", host: "a.local", address: address, port: 2))
  }

  @Test func describesADevice() {
    #expect("\(LocalNetworkChange.found("kitchen").device!)" == "kitchen at kitchen.local, port 4000")
  }

  private final class Lists {
    var all: [[LocalDevice]] = []
    var names: [[String]] { all.map { $0.map(\.name) } }
  }

  private func search() -> Lists {
    let lists = Lists()
    LocalNetwork(driver: driver, name: "lamp").search("_lamp._tcp") { lists.all.append($0) }
    return lists
  }
}

extension LocalNetworkChange {
  fileprivate static func found(
    _ name: String, address: NetworkAddress = NetworkAddress(rawValue: 7), port: UInt16 = 4000
  ) -> Self {
    Self(name: name, device: LocalDevice(name: name, host: "\(name).local", address: address, port: port))
  }

  fileprivate static func gone(_ name: String) -> Self { Self(name: name, device: nil) }
}
