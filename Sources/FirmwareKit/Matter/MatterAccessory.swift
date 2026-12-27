/// Something that a home can control or read, such as a `MatterLight`. Give it to `MatterManager`.
///
/// One board can offer several accessories. Use them only on the main task.
public class MatterAccessory {
  let type: MatterAccessoryType
  private var identifyHandler: ((Bool) -> Void)?
  /// Tells every home about a value. `MatterManager` fills it in.
  var sender: ((MatterValue) -> Void)?

  init(type: MatterAccessoryType) {
    self.type = type
  }

  /// Sets the closure that runs if someone wants to know which accessory this is, for example while
  /// adding it to a home. After `true`, draw attention, such as with a blinking LED. Stop after
  /// `false`.
  public func onIdentify(_ handler: @escaping (_ isActive: Bool) -> Void) {
    identifyHandler = handler
  }

  final func identify(_ isActive: Bool) {
    identifyHandler?(isActive)
  }

  /// Matter has started, so the accessory can send values from now on. `savedValue` is what Matter
  /// remembers from before, or `nil` if homes cannot change this accessory.
  func didStart(with savedValue: MatterValue?) {}

  /// A home has changed the value.
  func receive(_ value: MatterValue) {}
}
