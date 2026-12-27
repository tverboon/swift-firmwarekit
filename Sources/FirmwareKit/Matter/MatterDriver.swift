/// What `MatterManager` needs from Matter. Implement it to support another chip.
public protocol MatterDriver: AnyObject {
  /// The digits that someone types in an app to add the board to their home.
  var pairingCode: String { get }

  /// Starts Matter with these accessories, in this order. The driver runs `onEvent` on the main task,
  /// and never inside a call to one of these functions.
  ///
  /// Returns what Matter has saved for each accessory, such as whether a light is on. This is `nil`
  /// for an accessory that homes cannot change, such as a sensor.
  func start(accessories: [MatterAccessoryType], _ onEvent: @escaping (MatterDriverEvent) -> Void)
    -> [MatterValue?]

  /// Tells every home the new value of an accessory. `accessory` is its place in the list, starting
  /// at 0.
  func send(_ value: MatterValue, from accessory: Int)

  /// Ends the pairing with every home, erases the name and password of the network, and starts the
  /// board again.
  func unpair()
}
