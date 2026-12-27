/// What the driver reports to `MatterManager`. `accessory` is its place in the list, starting at 0.
public enum MatterDriverEvent: Sendable {
  /// A home has changed the value.
  case received(MatterValue, accessory: Int)
  /// Someone wants to know which accessory this is, or knows it now.
  case identify(isActive: Bool, accessory: Int)
  case event(MatterEvent)
}
