import CESP
import FirmwareKit

/// The time of the chip, and the time server (NTP) that sets it.
public final class ESPTimeDriver: TimeDriver {
  /// ESP-IDF's callback has no context, so it finds the closure here.
  private static let onUpdate = MainOnly<(() -> Void)?>(nil)

  private let server: StaticString
  private var isStarted = false

  /// `timeZone` is in POSIX format. For example, "CET-1CEST,M3.5.0,M10.5.0/3" is one hour ahead
  /// of UTC, with summer time from the last Sunday of March until the last Sunday of October.
  public init(timeZone: String, server: StaticString = "pool.ntp.org") {
    self.server = server
    setenv("TZ", timeZone, 1)
    tzset()
  }

  /// Can be used from any task.
  static var now: Timestamp { Timestamp(timeIntervalSince1970: Double(time(nil))) }

  public var now: Timestamp { Self.now }

  public func secondsFromUTC(at moment: Timestamp) -> Int {
    var seconds = time_t(moment.timeIntervalSince1970.rounded(.down))
    var local = tm()
    localtime_r(&seconds, &local)
    // `timegm` reads the local time as if it is UTC, so it is wrong by exactly the difference.
    return Int(timegm(&local) - seconds)
  }

  public func start(_ onUpdate: @escaping () -> Void) {
    Self.onUpdate.value = onUpdate
  }

  /// After the first time, ESP-IDF also asks again every hour.
  public func askTimeServer() {
    if isStarted {
      check(esp_netif_sntp_start(), "esp_netif_sntp_start")
      return
    }
    isStarted = true

    var config = esp_sntp_config_t()
    config.start = true
    config.num_of_servers = 1
    // ESP-IDF keeps this pointer. That is safe, because a StaticString always exists.
    config.servers = UnsafeRawPointer(server.utf8Start).assumingMemoryBound(to: CChar.self)
    // Runs on ESP-IDF's network task.
    config.sync_cb = { _ in WorkQueue.main.async { ESPTimeDriver.onUpdate.value?() } }
    check(esp_netif_sntp_init(&config), "esp_netif_sntp_init")
  }
}

extension SystemClock {
  /// Uses the clock of the chip. For the format of `timeZone`, see `ESPTimeDriver`.
  public convenience init(timeZone: String, server: StaticString = "pool.ntp.org") {
    self.init(driver: ESPTimeDriver(timeZone: timeZone, server: server))
  }
}
