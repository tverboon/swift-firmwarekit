import CMatter
import FirmwareKit
import FirmwareKitESP

/// Matter over Wi-Fi, with Espressif's `esp_matter` component.
///
/// It uses Bluetooth for pairing and then turns it off, so do not use a `BluetoothManager` too.
public final class ESPMatterDriver: MatterDriver {
  /// What Matter reports on its own task. The main task then does the work.
  private enum Report: Sendable {
    case lightChanged(id: UInt16)
    case identify(id: UInt16, isActive: Bool)
    case event(MatterEvent)
  }

  /// The ID that Matter gave to each accessory, in the order of the list.
  private var ids: [UInt16] = []

  public init() {}

  public var pairingCode: String {
    guard let code = matter_pairing_code() else { fail("Matter has no pairing code") }
    return String(cString: code)
  }

  public func start(accessories: [MatterAccessoryType], _ onEvent: @escaping (MatterDriverEvent) -> Void)
    -> [MatterValue?]
  {
    startStorage()

    let inbox = MainInbox<Report> { reports in
      for report in reports { self.handle(report, onEvent) }
    }
    let callbacks = matter_callbacks_t(
      light_changed: { id, context in ESPMatterDriver.add(.lightChanged(id: id), to: context) },
      identify: { id, isActive, context in
        ESPMatterDriver.add(.identify(id: id, isActive: isActive), to: context)
      },
      event: { event, context in
        if let event = MatterEvent(event) { ESPMatterDriver.add(.event(event), to: context) }
      })
    // Retained forever, because Matter never stops.
    let context = Unmanaged.passRetained(inbox).toOpaque()
    if !matter_create(callbacks, context) { fail("Matter cannot be created") }

    ids = accessories.map { accessory in
      let id =
        switch accessory {
        case .light: matter_add_light()
        case .temperatureSensor: matter_add_temperature_sensor()
        }
      if id == 0 { fail("too many Matter accessories: raise CONFIG_ESP_MATTER_MAX_DYNAMIC_ENDPOINT_COUNT") }
      return id
    }
    if !matter_start() { fail("Matter does not start") }

    return zip(accessories, ids).map { accessory, id in
      switch accessory {
      case .light: .isOn(matter_light_is_on(id))
      case .temperatureSensor: nil
      }
    }
  }

  public func send(_ value: MatterValue, from accessory: Int) {
    let id = ids[accessory]
    let isSent =
      switch value {
      case .isOn(let isOn): matter_send_light(id, isOn)
      case .temperature(let hundredths?): matter_send_temperature(id, hundredths)
      case .temperature(nil): matter_send_unknown_temperature(id)
      }
    if !isSent { fail("Matter does not accept a value of accessory \(accessory)") }
  }

  public func unpair() {
    matter_unpair()
  }

  private func handle(_ report: Report, _ onEvent: (MatterDriverEvent) -> Void) {
    switch report {
    case .lightChanged(let id):
      guard let place = ids.firstIndex(of: id) else { return }
      // Asks for the state of this moment, because the program can have changed it in the meantime.
      onEvent(.received(.isOn(matter_light_is_on(id)), accessory: place))
    case .identify(let id, let isActive):
      guard let place = ids.firstIndex(of: id) else { return }
      onEvent(.identify(isActive: isActive, accessory: place))
    case .event(let event):
      onEvent(.event(event))
    }
  }

  /// Called on the task of Matter.
  private static func add(_ report: Report, to context: UnsafeMutableRawPointer?) {
    guard let context else { return }
    Unmanaged<MainInbox<Report>>.fromOpaque(context).takeUnretainedValue().add(report)
  }
}

extension MatterManager {
  /// Uses Matter over Wi-Fi. Create only one.
  ///
  /// Homes remember an accessory by its place in the list. So add new accessories at the end. After any
  /// other change of the list, call `unpair()` once, and pair the board again.
  public convenience init(accessories: [MatterAccessory]) {
    self.init(driver: ESPMatterDriver(), accessories: accessories)
  }
}

extension MatterEvent {
  init?(_ event: matter_event_t) {
    switch event {
    case MATTER_READY_TO_PAIR: self = .readyToPair
    case MATTER_PAIRING: self = .pairing
    case MATTER_PAIRED: self = .paired
    case MATTER_PAIRING_FAILED: self = .pairingFailed
    case MATTER_CONNECTED: self = .connected
    case MATTER_DISCONNECTED: self = .disconnected
    case MATTER_REMOVED: self = .removed
    default: return nil
    }
  }
}
