@testable import FirmwareKit

/// A local network without other devices: the test decides who comes and goes.
final class FakeLocalNetworkDriver: LocalNetworkDriver {
  let boardCode = "3fa2"
  private(set) var startedNames: [String] = []
  private(set) var offers: [String] = []
  private(set) var searches: [String] = []
  private var onNameChange: ((String) -> Void)?
  private var onChange: [([LocalNetworkChange]) -> Void] = []

  func start(name: String, _ onNameChange: @escaping (String) -> Void) {
    startedNames.append(name)
    self.onNameChange = onNameChange
  }

  func offer(_ type: LocalServiceType, port: UInt16) { offers.append("\(type) \(port)") }

  func search(_ type: LocalServiceType, _ onChange: @escaping ([LocalNetworkChange]) -> Void) {
    searches.append("\(type)")
    self.onChange.append(onChange)
  }

  func changeName(to name: String) { onNameChange?(name) }

  /// Reports changes to one of the searches, in the order in which they started.
  func report(_ changes: [LocalNetworkChange], toSearch index: Int = 0) { onChange[index](changes) }
}
