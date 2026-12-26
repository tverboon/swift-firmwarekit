import CESP

/// A GPIO pin that drives a signal HIGH or LOW.
public struct OutputPin {
  private let pin: gpio_num_t

  public init(_ number: Int32, high: Bool) {
    pin = gpio_num_t(number)
    check(gpio_reset_pin(pin), "gpio_reset_pin")
    check(gpio_set_level(pin, high ? 1 : 0), "gpio_set_level")
    check(gpio_set_direction(pin, GPIO_MODE_OUTPUT), "gpio_set_direction")
  }

  public func set(high: Bool) {
    gpio_set_level(pin, high ? 1 : 0)
  }
}
