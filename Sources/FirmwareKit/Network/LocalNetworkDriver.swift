/// What `LocalNetwork` needs from the network. Implement it to support another chip.
///
/// All calls come from the main task, and the driver also runs all closures there.
public protocol LocalNetworkDriver: AnyObject {
  /// A short code that is always the same for this board, and different for others, such as "3fa2".
  var boardCode: String { get }

  /// Announces the name now, and each time when the network comes back. If another device uses the
  /// same name, the driver can choose a new one, and reports it.
  func start(name: String, _ onNameChange: @escaping (String) -> Void)

  /// Announces a service under the name of the board.
  func offer(_ type: LocalServiceType, port: UInt16)

  /// Keeps searching, and reports each device that comes, changes or goes.
  func search(_ type: LocalServiceType, _ onChange: @escaping ([LocalNetworkChange]) -> Void)
}
