import CESP
import FirmwareKit

/// The Bluetooth radio of the board, with NimBLE from ESP-IDF. Create only one.
public final class ESPBluetoothDriver: BluetoothDriver {
  /// NimBLE's start and reset callbacks have no context, so they find the driver here.
  private static let current = MainOnly<ESPBluetoothDriver?>(nil)

  private var onEvent: (BluetoothDriverEvent) -> Void = { _ in }
  private var name: [UInt8] = []
  private var server: GATTServer?
  private var ownAddressType: UInt8 = 0
  /// Whether devices can connect with the current broadcast.
  private var isConnectable = false

  public init() {}

  public func start(
    name: String, services: [BluetoothService], _ onEvent: @escaping (BluetoothDriverEvent) -> Void
  ) {
    WorkQueue.main.requireCurrent()
    if Self.current.value != nil { fail("Bluetooth is already started") }
    Self.current.value = self
    self.onEvent = onEvent
    self.name = Array(name.utf8)

    startStorage()
    check(nimble_port_init(), "nimble_port_init")
    if !services.isEmpty { server = GATTServer(services, deviceName: name) }

    // These run on NimBLE's own task.
    nimble_set_callbacks(
      { WorkQueue.main.async { ESPBluetoothDriver.current.value?.didStart() } },
      { _ in ESPBluetoothDriver.send(.stopped) })
    nimble_port_freertos_init { _ in
      nimble_port_run()
      nimble_port_freertos_deinit()
    }
  }

  public func broadcast(_ bytes: [UInt8], isConnectable: Bool) throws(BluetoothError) {
    try setAdvertisedFields(bytes)
    if ble_gap_adv_active() != 0 {
      if isConnectable == self.isConnectable { return }
      ble_gap_adv_stop()
    }
    self.isConnectable = isConnectable

    var parameters = ble_gap_adv_params()
    parameters.conn_mode = UInt8(isConnectable ? BLE_GAP_CONN_MODE_UND : BLE_GAP_CONN_MODE_NON)
    parameters.disc_mode = UInt8(BLE_GAP_DISC_MODE_GEN)
    let result = ble_gap_adv_start(
      ownAddressType, nil, Int32.max, &parameters,
      { event, _ in
        // Runs on NimBLE's task, also for the connections that this broadcast starts.
        switch Int32(event?.pointee.type ?? 0) {
        case BLE_GAP_EVENT_CONNECT, BLE_GAP_EVENT_ADV_COMPLETE: ESPBluetoothDriver.send(.broadcastEnded)
        case BLE_GAP_EVENT_DISCONNECT: ESPBluetoothDriver.send(.connectionEnded)
        default: break
        }
        return 0
      }, nil)
    try Self.throwIfFailed(result)
  }

  public func sendUpdate(of characteristic: AnyCharacteristic) {
    server?.sendUpdate(of: characteristic)
  }

  /// Can be called from any task.
  private static func send(_ event: BluetoothDriverEvent) {
    WorkQueue.main.async { current.value?.onEvent(event) }
  }

  /// NimBLE also calls this after it has restarted by itself because of an error.
  private func didStart() {
    guard ble_hs_util_ensure_addr(0) == 0, ble_hs_id_infer_auto(0, &ownAddressType) == 0 else {
      fail("no Bluetooth address")
    }
    onEvent(.ready)
  }

  private func setAdvertisedFields(_ bytes: [UInt8]) throws(BluetoothError) {
    let result = name.withUnsafeBufferPointer { name in
      bytes.withUnsafeBufferPointer { bytes in
        var fields = ble_hs_adv_fields()
        fields.flags = UInt8(BLE_HS_ADV_F_DISC_GEN | BLE_HS_ADV_F_BREDR_UNSUP)
        fields.name = name.baseAddress
        fields.name_len = UInt8(clamping: name.count)
        fields.name_is_complete = 1
        fields.mfg_data = bytes.baseAddress
        fields.mfg_data_len = UInt8(clamping: bytes.count)
        return ble_gap_adv_set_fields(&fields)
      }
    }
    try Self.throwIfFailed(result)
  }

  private static func throwIfFailed(_ result: Int32) throws(BluetoothError) {
    if result == BLE_HS_ENOMEM { throw .noFreeConnection }
    if result != 0 { throw .other(code: Int(result)) }
  }
}

extension BluetoothManager {
  /// Uses the radio of the board. Create only one.
  public convenience init(name: String, services: [BluetoothService] = []) {
    self.init(driver: ESPBluetoothDriver(), name: name, services: services)
  }
}
