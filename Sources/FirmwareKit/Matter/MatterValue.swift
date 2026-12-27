/// One value of a Matter accessory. Accessories that can do the same, such as a light and a plug, use
/// the same value.
public enum MatterValue: Equatable, Sendable {
  case isOn(Bool)
  /// In hundredths of a degree Celsius, or `nil` if the temperature is unknown.
  case temperature(hundredths: Int16?)
}
