import CESP
import FirmwareKit

/// Simple web requests with ESP-IDF.
///
/// It refuses servers with a fake or expired certificate. For that it needs the date, so
/// `SystemClock` must have the time first. A plain `http://` address does not need the date, but
/// everyone on the network can read and change the answer.
///
/// The list of trusted certificates takes 66 KB. If you only use `http://`, you can leave it out with
/// `CONFIG_MBEDTLS_CERTIFICATE_BUNDLE=n`. Then every `https://` address fails.
public final class ESPWebClient: WebClient {
  /// Longer answers give `WebError.incomplete`.
  private static let maximumBytes = 4096

  public init() {}

  public func get(_ url: String, then completion: @escaping (Result<[UInt8], WebError>) -> Void) {
    WorkQueue.background.async {
      Result { () throws(WebError) in try Self.fetch(url) }
    } then: { completion($0) }
  }

  /// Waits for the whole answer, which can take many seconds.
  private static func fetch(_ url: String) throws(WebError) -> [UInt8] {
    let isEncrypted = !url.utf8.starts(with: "http://".utf8)
    if isEncrypted && !SystemClock.isSet(ESPTimeDriver.now) { throw .unknownDate }

    // The client copies the address, so the pointer only has to live here.
    let client = url.withCString { address in
      var config = esp_http_client_config_t()
      config.url = address
      config.timeout_ms = 10_000
      // Checks that the server is the real one.
      use_certificate_list(&config)
      return esp_http_client_init(&config)
    }
    guard let client else { throw .noConnection }
    defer { esp_http_client_cleanup(client) }

    guard esp_http_client_open(client, 0) == ESP_OK, esp_http_client_fetch_headers(client) >= 0 else {
      throw .noConnection
    }
    let status = Int(esp_http_client_get_status_code(client))
    guard status == 200 else { throw .status(status) }

    let answer = [UInt8](unsafeUninitializedCapacity: maximumBytes) { buffer, count in
      let result = buffer.withMemoryRebound(to: CChar.self) {
        esp_http_client_read_response(client, $0.baseAddress, Int32($0.count))
      }
      count = max(0, Int(result))
    }
    guard esp_http_client_is_complete_data_received(client) else { throw .incomplete }
    return answer
  }
}
