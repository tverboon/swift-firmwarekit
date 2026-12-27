/// A sensor that tells every home the temperature.
///
/// ```swift
/// let sensor = MatterTemperatureSensor()
/// sensor.celsius = 21.5
/// ```
public final class MatterTemperatureSensor: MatterAccessory {
  private var hundredths: Int16?

  public init() {
    super.init(type: .temperatureSensor)
  }

  /// The temperature, or `nil` if it is unknown. If you change it by at least 0.01 degree, every home
  /// hears about it.
  ///
  /// Matter has no temperatures below -273.15 or above 327.67 degrees. Those count as unknown.
  public var celsius: Float? {
    didSet {
      let newValue = celsius.flatMap(Self.hundredths)
      if newValue == hundredths { return }
      hundredths = newValue
      sender?(.temperature(hundredths: newValue))
    }
  }

  override func didStart(with savedValue: MatterValue?) {
    if hundredths != nil { sender?(.temperature(hundredths: hundredths)) }
  }

  private static func hundredths(_ celsius: Float) -> Int16? {
    let value = (celsius * 100).rounded()
    // Also false if it is not a number.
    guard value >= -27315, value <= 32767 else { return nil }
    return Int16(value)
  }
}
