import CESP
import FirmwareKit

/// Names and services on the local network, with Espressif's `mdns` component. It has a small task of
/// its own, which starts only if you use this.
///
/// The component can offer 10 services by default. Change `CONFIG_MDNS_MAX_SERVICES` if you need more.
public final class ESPLocalNetworkDriver: LocalNetworkDriver {
  public init() {}

  /// The last two bytes of the address that each chip gets in the factory.
  public var boardCode: String {
    var address: (UInt8, UInt8, UInt8, UInt8, UInt8, UInt8) = (0, 0, 0, 0, 0, 0)
    withUnsafeMutableBytes(of: &address) { bytes in
      check(esp_read_mac(bytes.baseAddress, ESP_MAC_BASE), "esp_read_mac")
    }
    let code = String(UInt32(address.4) << 8 | UInt32(address.5), radix: 16)
    return String(repeating: "0", count: 4 - code.utf8.count) + code
  }

  public func start(name: String, _ onNameChange: @escaping (String) -> Void) {
    // The component listens to Wi-Fi events, so it needs these two, also before Wi-Fi starts.
    check(esp_netif_init(), "esp_netif_init")
    startEventLoop()
    check(mdns_init(), "mdns_init")
    check(mdns_hostname_set(name), "mdns_hostname_set")

    // Runs on the task of the component: only read the name and move it to the main task.
    let callback: mdns_hostname_changed_cb_t = { name, context in
      guard let name, let context else { return }
      let newName = String(cString: name)
      let onNameChange = Unmanaged<MainOnly<(String) -> Void>>.fromOpaque(context).takeUnretainedValue()
      WorkQueue.main.async { onNameChange.value(newName) }
    }
    // Retained forever, because the component keeps this pointer.
    let context = Unmanaged.passRetained(MainOnly(onNameChange)).toOpaque()
    check(mdns_register_hostname_changed_callback(callback, context), "mdns_register_hostname_changed_callback")
  }

  public func offer(_ type: LocalServiceType, port: UInt16) {
    // Without a name for the service, the component uses the name of the board.
    check(mdns_service_add(nil, type.name, type.transport, port, nil, 0), "mdns_service_add")
  }

  public func search(_ type: LocalServiceType, _ onChange: @escaping ([LocalNetworkChange]) -> Void) {
    // Runs on the task of the component, once for each device: only read the result.
    let callback: mdns_browse_handler_t = { result, context in
      guard let result, let context, let change = LocalNetworkChange(result.pointee) else { return }
      Unmanaged<MainInbox<LocalNetworkChange>>.fromOpaque(context).takeUnretainedValue().add(change)
    }
    // Retained forever, because the search never stops.
    let context = Unmanaged.passRetained(MainInbox(onChange)).toOpaque()
    if mdns_browse_new_with_context(type.name, type.transport, callback, context) == nil {
      fail("cannot search for \(type)")
    }
  }
}

extension LocalNetwork {
  /// Uses the network of the board. You can create it before Wi-Fi is connected.
  ///
  /// `name` can have letters, digits and hyphens. With `addsCode: false`, the board has exactly this
  /// name. Do that only if no other device uses it.
  public convenience init(name: String, addsCode: Bool = true) {
    self.init(driver: ESPLocalNetworkDriver(), name: name, addsCode: addsCode)
  }
}

extension LocalNetworkChange {
  /// `nil` if the result does not have everything yet. Then another one follows.
  fileprivate init?(_ result: mdns_result_t) {
    // The component reports IPv4 and IPv6 separately, and `NetworkAddress` is IPv4.
    guard result.ip_protocol == MDNS_IP_PROTOCOL_V4, let instance = result.instance_name else { return nil }
    let name = String(cString: instance)
    if result.ttl == 0 {
      self.init(name: name, device: nil)
      return
    }
    guard let host = result.hostname, let address = Self.address(in: result.addr) else { return nil }
    let device = LocalDevice(
      name: name, host: "\(String(cString: host)).local", address: address, port: result.port)
    self.init(name: name, device: device)
  }

  private static func address(in list: UnsafeMutablePointer<mdns_ip_addr_t>?) -> NetworkAddress? {
    var item = list
    while let current = item?.pointee {
      if current.addr.type == UInt8(ESP_IPADDR_TYPE_V4) {
        return NetworkAddress(rawValue: current.addr.u_addr.ip4.addr)
      }
      item = current.next
    }
    return nil
  }
}
