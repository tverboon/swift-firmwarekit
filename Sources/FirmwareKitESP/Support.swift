import CESP
import FirmwareKit

/// Stops the program if an ESP-IDF call failed. Use it only for errors that the
/// program cannot recover from.
public func check(_ result: esp_err_t, _ call: StaticString) {
  if result != ESP_OK {
    fail("\(call): \(String(cString: esp_err_to_name(result)))")
  }
}

/// Starts the task that ESP-IDF uses for its events. Can be called more than once.
func startEventLoop() {
  let result = esp_event_loop_create_default()
  // This error means that it runs already.
  if result != ESP_ERR_INVALID_STATE { check(result, "esp_event_loop_create_default") }
}

/// Starts the flash storage (NVS) where Wi-Fi and Bluetooth keep radio calibration data.
/// Can be called more than once.
public func startStorage() {
  var result = nvs_flash_init()
  if result == ESP_ERR_NVS_NO_FREE_PAGES || result == ESP_ERR_NVS_NEW_VERSION_FOUND {
    check(nvs_flash_erase(), "nvs_flash_erase")
    result = nvs_flash_init()
  }
  check(result, "nvs_flash_init")
}
