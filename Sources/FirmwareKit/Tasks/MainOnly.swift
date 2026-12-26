/// A value that only the main task can use. Other tasks can pass the box on, but not open it.
///
/// Like `@MainActor`, but it also works on chips without Swift concurrency. The compiler cannot
/// check who opens the box, so the program stops if another task tries it.
public final class MainOnly<Value>: @unchecked Sendable {
  private final class Content {
    var value: Value
    init(_ value: Value) { self.value = value }
  }

  /// Released by hand, so that the value is also destroyed on the main task.
  private let content: Unmanaged<Content>

  public init(_ value: Value) {
    content = Unmanaged.passRetained(Content(value))
  }

  deinit {
    if WorkQueue.main.isCurrent {
      content.release()
    } else {
      nonisolated(unsafe) let content = content
      WorkQueue.main.async { content.release() }
    }
  }

  /// Use it only on the main task.
  public var value: Value {
    get {
      WorkQueue.main.requireCurrent()
      return content.takeUnretainedValue().value
    }
    set {
      WorkQueue.main.requireCurrent()
      content.takeUnretainedValue().value = newValue
    }
  }
}
