import CESP
import FirmwareKit

/// The Wi-Fi radio of the board. ESP-IDF can start it only once.
public final class ESPWiFiDriver: WiFiDriver {
  public init() {}

  public func start(_ onEvent: @escaping (WiFiDriverEvent) -> Void) {
    WorkQueue.main.requireCurrent()
    startStorage()
    check(esp_netif_init(), "esp_netif_init")
    check(esp_event_loop_create_default(), "esp_event_loop_create_default")
    esp_netif_create_default_wifi_sta()
    check(wifi_init_default(), "esp_wifi_init")
    // `connect` always sets the network, so ESP-IDF does not have to store the password.
    check(esp_wifi_set_storage(WIFI_STORAGE_RAM), "esp_wifi_set_storage")
    check(esp_wifi_set_mode(WIFI_MODE_STA), "esp_wifi_set_mode")
    listen(onEvent)
    check(esp_wifi_start(), "esp_wifi_start")
  }

  public func connect(to network: WiFiNetwork) throws(WiFiDisconnectReason) {
    var config = network.driverConfig
    var result = esp_wifi_set_config(WIFI_IF_STA, &config)
    if result == ESP_OK { result = esp_wifi_connect() }
    if result != ESP_OK { throw .other(code: Int(result)) }
  }

  public func disconnect() {
    esp_wifi_disconnect()
  }

  private func listen(_ onEvent: @escaping (WiFiDriverEvent) -> Void) {
    // Runs on ESP-IDF's event task: only read the event and move it to the main task.
    let callback: esp_event_handler_t = { context, base, id, data in
      guard let context, let event = WiFiDriverEvent(base: base, id: id, data: data) else { return }
      let onEvent = Unmanaged<MainOnly<(WiFiDriverEvent) -> Void>>.fromOpaque(context).takeUnretainedValue()
      WorkQueue.main.async { onEvent.value(event) }
    }
    // Retained forever, because ESP-IDF keeps this pointer.
    let context = Unmanaged.passRetained(MainOnly(onEvent)).toOpaque()
    check(esp_event_handler_register(WIFI_EVENT, ESP_EVENT_ANY_ID, callback, context), "register WIFI_EVENT")
    check(esp_event_handler_register(IP_EVENT, ESP_EVENT_ANY_ID, callback, context), "register IP_EVENT")
  }
}

extension WiFiManager {
  /// Uses the radio of the board. Create only one.
  public convenience init() {
    self.init(driver: ESPWiFiDriver())
  }
}

extension WiFiDriverEvent {
  fileprivate init?(base: esp_event_base_t?, id: Int32, data: UnsafeMutableRawPointer?) {
    if base == WIFI_EVENT, id == Int32(WIFI_EVENT_STA_START.rawValue) {
      self = .ready
    } else if base == WIFI_EVENT, id == Int32(WIFI_EVENT_STA_DISCONNECTED.rawValue), let data {
      let event = data.assumingMemoryBound(to: wifi_event_sta_disconnected_t.self)
      self = .disconnected(WiFiDisconnectReason(code: Int(event.pointee.reason)))
    } else if base == IP_EVENT, id == Int32(IP_EVENT_STA_GOT_IP.rawValue), let data {
      let event = data.assumingMemoryBound(to: ip_event_got_ip_t.self)
      self = .connected(NetworkAddress(rawValue: event.pointee.ip_info.ip.addr))
    } else {
      return nil
    }
  }
}

extension WiFiDisconnectReason {
  /// `code` is a `wifi_err_reason_t` value.
  public init(code: Int) {
    switch wifi_err_reason_t(UInt32(code)) {
    case WIFI_REASON_NO_AP_FOUND, WIFI_REASON_NO_AP_FOUND_IN_RSSI_THRESHOLD:
      self = .networkNotFound
    case WIFI_REASON_NO_AP_FOUND_W_COMPATIBLE_SECURITY, WIFI_REASON_NO_AP_FOUND_IN_AUTHMODE_THRESHOLD:
      self = .unsupportedSecurity
    case WIFI_REASON_AUTH_FAIL, WIFI_REASON_4WAY_HANDSHAKE_TIMEOUT, WIFI_REASON_HANDSHAKE_TIMEOUT:
      self = .authenticationFailed
    case WIFI_REASON_BEACON_TIMEOUT:
      self = .signalLost
    // The router can end an attempt before or after it accepts the board, with the same message.
    case WIFI_REASON_ASSOC_FAIL, WIFI_REASON_AUTH_EXPIRE:
      self = .refused
    default:
      self = .other(code: code)
    }
  }
}

extension WiFiNetwork {
  /// `WiFiManager` has checked that the name and password fit.
  fileprivate var driverConfig: wifi_config_t {
    var station = wifi_sta_config_t()
    withUnsafeMutableBytes(of: &station.ssid) { $0.copyBytes(from: ssid.utf8) }
    withUnsafeMutableBytes(of: &station.password) { $0.copyBytes(from: password.utf8) }
    station.threshold.authmode = WIFI_AUTH_WPA2_PSK  // WPA2 or newer
    station.sae_pwe_h2e = WPA3_SAE_PWE_BOTH
    return wifi_config_t(sta: station)
  }
}
