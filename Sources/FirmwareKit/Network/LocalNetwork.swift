/// Gives the board a name on the local network, and finds other devices there. It uses mDNS, which
/// is also known as Bonjour.
///
/// ```swift
/// let network = LocalNetwork(name: "lamp")
/// network.offer("_lamp._tcp", port: 4000)
///
/// network.search("_lamp._tcp") { devices in
///   for device in devices { print(device) }
/// }
/// ```
///
/// Other devices can now find this one, and connect to a name such as `lamp-3fa2.local`. The code at
/// the end is always the same for this board. So boards with the same program have different names,
/// and each one keeps its name after a power cut.
///
/// You can create it before the network is ready. Create only one, and use it only on the main task.
public final class LocalNetwork {
  private let driver: any LocalNetworkDriver
  private var nameHandler: ((String) -> Void)?

  /// The name of this board, for example "lamp-3fa2".
  public private(set) var name: String
  /// The name to connect to, for example "lamp-3fa2.local".
  public var host: String { "\(name).local" }

  /// Creates it with your own driver. The module for your chip can have a shorter `init`.
  ///
  /// `name` can have letters, digits and hyphens. With `addsCode: false`, the board has exactly this
  /// name. Do that only if no other device uses it.
  public init(driver: any LocalNetworkDriver, name: String, addsCode: Bool = true) {
    let fullName = addsCode ? "\(name)-\(driver.boardCode)" : name
    // The driver can add a number, so do not use all 63 bytes that are possible.
    if !NetworkName.isValid(fullName.utf8, maximumLength: 50) {
      fail("a name on the network must have 1 to 50 letters, digits and hyphens, together with its code")
    }
    self.driver = driver
    self.name = fullName
    driver.start(name: fullName) { self.changeName($0) }
  }

  /// Sets the closure that runs if the board gets another name, such as "lamp-2". That happens if two
  /// devices use the same name, and then only one of them can keep it.
  public func onNameChange(_ handler: @escaping (String) -> Void) {
    nameHandler = handler
  }

  /// Tells other devices what this board offers, and on which port. This does not open the port: use
  /// for example a `MessageServer` for that.
  public func offer(_ type: LocalServiceType, port: UInt16) {
    driver.offer(type, port: port)
  }

  /// Searches for other devices that offer this. It never stops, and runs the closure with the
  /// complete list each time when a device comes, changes or goes.
  ///
  /// A device that loses its power can stay in the list for more than an hour. So connect to a device
  /// to know whether it is really there.
  public func search(_ type: LocalServiceType, _ onChange: @escaping ([LocalDevice]) -> Void) {
    var devices: [LocalDevice] = []
    driver.search(type) { changes in
      if self.update(&devices, with: changes) { onChange(devices) }
    }
  }

  /// Returns whether the list is different now.
  private func update(_ devices: inout [LocalDevice], with changes: [LocalNetworkChange]) -> Bool {
    var isChanged = false
    for change in changes {
      let index = devices.firstIndex { $0.name.bytesEqual(change.name) }
      if let device = change.device {
        if device.host.bytesEqual(host) { continue }  // This board itself.
        if let index {
          if devices[index] == device { continue }
          devices[index] = device
        } else {
          devices.append(device)
        }
        isChanged = true
      } else if let index {
        devices.remove(at: index)
        isChanged = true
      }
    }
    return isChanged
  }

  private func changeName(_ newName: String) {
    if newName.bytesEqual(name) { return }
    name = newName
    nameHandler?(newName)
  }
}
