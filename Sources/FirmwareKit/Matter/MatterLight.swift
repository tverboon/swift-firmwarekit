/// A light that a home can switch on and off.
///
/// ```swift
/// let light = MatterLight()
/// light.onReceive { isOn in led.set(on: isOn) }
/// ```
public final class MatterLight: MatterAccessory {
  private var state = false
  private var handler: ((Bool) -> Void)?

  public init() {
    super.init(type: .light)
  }

  /// Whether the light is on. If you change it, every home hears about it. Do that for example after
  /// someone pressed a button on the board.
  ///
  /// Matter saves the state, also without power. `MatterManager` starts with the saved state, so a
  /// change before that has no effect.
  public var isOn: Bool {
    get { state }
    set {
      if newValue == state { return }
      state = newValue
      sender?(.isOn(newValue))
    }
  }

  /// Sets the closure that runs if a home has switched the light. It does not run when you change
  /// `isOn` yourself.
  ///
  /// It also runs once at the start, so that the lamp shows the saved state.
  public func onReceive(_ handler: @escaping (_ isOn: Bool) -> Void) {
    self.handler = handler
  }

  override func didStart(with savedValue: MatterValue?) {
    if case .isOn(let savedState)? = savedValue { state = savedState }
    // Later, because most programs set the closure after they create the manager.
    WorkQueue.main.after(milliseconds: 0) { self.handler?(self.state) }
  }

  override func receive(_ value: MatterValue) {
    guard case .isOn(let newState) = value, newState != state else { return }
    state = newState
    handler?(newState)
  }
}
