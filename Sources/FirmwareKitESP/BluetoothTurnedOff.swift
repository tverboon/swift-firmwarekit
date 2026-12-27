import FirmwareKit

// The build uses this file instead of the Bluetooth driver if Bluetooth is off in ESP-IDF. Without it,
// the compiler could not say what is wrong.

@available(
  *, unavailable,
  message: "Bluetooth is off. Add CONFIG_BT_ENABLED=y and CONFIG_BT_NIMBLE_ENABLED=y to sdkconfig.defaults, delete sdkconfig, and build again."
)
public final class ESPBluetoothDriver {
  public init() {}
}

extension BluetoothManager {
  @available(
    *, unavailable,
    message: "Bluetooth is off. Add CONFIG_BT_ENABLED=y and CONFIG_BT_NIMBLE_ENABLED=y to sdkconfig.defaults, delete sdkconfig, and build again."
  )
  public convenience init(name: String, services: [BluetoothService] = []) {
    fail("Bluetooth is off")
  }
}
