import CESP
import FirmwareKit

/// Gives the services to NimBLE as C tables.
final class GATTServer {
  /// NimBLE fills in the number of each characteristic when it starts.
  private var handles: [(characteristic: AnyCharacteristic, number: UnsafeMutablePointer<UInt16>)] = []

  /// Create it once, before NimBLE runs. NimBLE keeps the tables, so their memory is never freed.
  init(_ services: [BluetoothService], deviceName: String) {
    ble_svc_gap_init()
    ble_svc_gatt_init()
    guard deviceName.withCString({ ble_svc_gap_device_name_set($0) }) == 0 else {
      fail("Bluetooth name is too long")
    }

    let table = Self.makeTable(services.map(makeDefinition), end: ble_gatt_svc_def())
    guard ble_gatts_count_cfg(table) == 0, ble_gatts_add_svcs(table) == 0 else {
      fail("cannot add Bluetooth services")
    }
  }

  /// NimBLE reads the new value with `access_cb`, and sends it to the devices that want it.
  func sendUpdate(of characteristic: AnyCharacteristic) {
    for handle in handles where handle.characteristic === characteristic {
      ble_gatts_chr_updated(handle.number.pointee)
    }
  }

  private func makeDefinition(_ service: BluetoothService) -> ble_gatt_svc_def {
    var definition = ble_gatt_svc_def()
    definition.type = UInt8(BLE_GATT_SVC_TYPE_PRIMARY)
    definition.uuid = Self.makeUUID(service.id)
    let characteristics = Self.makeTable(service.characteristics.map(makeDefinition), end: ble_gatt_chr_def())
    definition.characteristics = UnsafePointer(characteristics)
    return definition
  }

  private func makeDefinition(_ characteristic: AnyCharacteristic) -> ble_gatt_chr_def {
    var definition = ble_gatt_chr_def()
    definition.uuid = Self.makeUUID(characteristic.id)
    definition.flags = ble_gatt_chr_flags(BLE_GATT_CHR_F_READ | BLE_GATT_CHR_F_NOTIFY)
    if characteristic.isWritable { definition.flags |= ble_gatt_chr_flags(BLE_GATT_CHR_F_WRITE) }

    let handle = UnsafeMutablePointer<UInt16>.allocate(capacity: 1)
    handle.initialize(to: 0)
    definition.val_handle = handle
    handles.append((characteristic, handle))

    definition.arg = Unmanaged.passRetained(characteristic).toOpaque()
    // Runs on NimBLE's task.
    definition.access_cb = { _, _, context, argument in
      guard let context, let argument else { return BLE_ATT_ERR_UNLIKELY }
      let characteristic = Unmanaged<AnyCharacteristic>.fromOpaque(argument).takeUnretainedValue()
      return GATTServer.access(characteristic, context.pointee)
    }
    return definition
  }

  /// Returns 0, or a Bluetooth error for the connected device.
  private static func access(_ characteristic: AnyCharacteristic, _ context: ble_gatt_access_ctxt) -> Int32 {
    switch Int32(context.op) {
    case BLE_GATT_ACCESS_OP_READ_CHR:
      let bytes = characteristic.read()
      let result = mbuf_append(context.om, bytes, UInt16(bytes.count))
      return result == 0 ? 0 : BLE_ATT_ERR_INSUFFICIENT_RES

    case BLE_GATT_ACCESS_OP_WRITE_CHR:
      var buffer = [UInt8](repeating: 0, count: 64)
      var count: UInt16 = 0
      guard ble_hs_mbuf_to_flat(context.om, &buffer, UInt16(buffer.count), &count) == 0,
        characteristic.write(Array(buffer.prefix(Int(count))))
      else { return BLE_ATT_ERR_INVALID_ATTR_VALUE_LEN }
      return 0

    default:
      return BLE_ATT_ERR_UNLIKELY
    }
  }

  /// NimBLE finds the end of a table by an empty element.
  private static func makeTable<Element>(_ elements: [Element], end: Element) -> UnsafeMutablePointer<Element> {
    let table = UnsafeMutablePointer<Element>.allocate(capacity: elements.count + 1)
    for (index, element) in elements.enumerated() {
      (table + index).initialize(to: element)
    }
    (table + elements.count).initialize(to: end)
    return table
  }

  /// `BluetoothManager` has checked that the ID has 16 bytes.
  private static func makeUUID(_ id: [UInt8]) -> UnsafePointer<ble_uuid_t> {
    let uuid = UnsafeMutablePointer<ble_uuid128_t>.allocate(capacity: 1)
    uuid.initialize(to: ble_uuid128_t())
    uuid.pointee.u.type = UInt8(BLE_UUID_TYPE_128)
    // NimBLE wants the last byte first.
    withUnsafeMutableBytes(of: &uuid.pointee.value) { $0.copyBytes(from: id.reversed()) }
    return UnsafeRawPointer(uuid).assumingMemoryBound(to: ble_uuid_t.self)
  }
}
