/// Collects values from other tasks, and gives them to a closure on the main task, all at once.
///
/// All values together need only one place in the main queue. So use it if something outside the
/// program decides how many there are, for example the number of devices on the network.
public final class MainInbox<Value: Sendable>: Sendable {
  private struct Content {
    var values: [Value] = []
    var isDeliveryPlanned = false
  }

  private let content = Protected(Content())
  private let maximumCount: Int
  private let handler: MainOnly<([Value]) -> Void>

  /// `maximumCount` limits how much memory the waiting values can use.
  public init(maximumCount: Int = 100, _ handler: @escaping ([Value]) -> Void) {
    self.maximumCount = maximumCount
    self.handler = MainOnly(handler)
  }

  /// Adds a value. Can be used from any task. Returns `false` if there are too many values waiting,
  /// and then this one is lost.
  @discardableResult
  public func add(_ value: Value) -> Bool {
    var mustPlan = false
    let isAdded = content.withLock { content in
      guard content.values.count < maximumCount else { return false }
      content.values.append(value)
      mustPlan = !content.isDeliveryPlanned
      content.isDeliveryPlanned = true
      return true
    }
    if mustPlan { WorkQueue.main.async { self.deliver() } }
    return isAdded
  }

  private func deliver() {
    let values = content.withLock { content in
      let values = content.values
      content = Content()
      return values
    }
    handler.value(values)
  }
}
