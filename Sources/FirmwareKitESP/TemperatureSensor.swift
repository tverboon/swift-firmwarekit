import CESP

/// The sensor inside the chip. It measures the chip itself, so it is warmer than the room.
public final class TemperatureSensor {
  private var handle: temperature_sensor_handle_t?

  public init() {
    var config = temperature_sensor_config_t()
    config.range_min = -10
    config.range_max = 80
    check(temperature_sensor_install(&config, &handle), "temperature_sensor_install")
    check(temperature_sensor_enable(handle), "temperature_sensor_enable")
  }

  /// In degrees Celsius, or `nil` if the sensor has no valid value now.
  public func read() -> Float? {
    var celsius: Float = 0
    guard temperature_sensor_get_celsius(handle, &celsius) == ESP_OK else { return nil }
    return celsius
  }
}
