/// A LED on a GPIO pin. With `activeLow`, a LOW pin turns the LED on.
public final class Led {
  private let pin: OutputPin
  private let activeLow: Bool
  public private(set) var isOn = false

  public init(gpioPin: Int32, activeLow: Bool) {
    self.pin = OutputPin(gpioPin, high: activeLow)
    self.activeLow = activeLow
  }

  public func set(on: Bool) {
    isOn = on
    pin.set(high: on != activeLow)
  }

  public func toggle() {
    set(on: !isOn)
  }
}
