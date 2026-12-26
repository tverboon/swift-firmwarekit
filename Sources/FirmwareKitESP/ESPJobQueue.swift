import CESP
import FirmwareKit

/// `@unchecked`, because the compiler does not know that all tasks can use a FreeRTOS queue safely.
final class ESPJobQueue: JobQueue, @unchecked Sendable {
  private final class Job: Sendable {
    let action: @Sendable () -> Void
    init(_ action: @escaping @Sendable () -> Void) { self.action = action }
  }

  /// Holds retained `Job` pointers.
  private let queue: QueueHandle_t

  init(length: Int) {
    let size = UInt32(MemoryLayout<UnsafeMutableRawPointer>.size)
    guard let queue = xQueueGenericCreate(UInt32(length), size, 0) else { fail("cannot create queue") }
    self.queue = queue
  }

  func add(_ action: @escaping @Sendable () -> Void) -> Bool {
    let job = Unmanaged.passRetained(Job(action))
    var pointer = job.toOpaque()
    if xQueueGenericSend(queue, &pointer, 0, 0) == 1 { return true }
    job.release()
    return false
  }

  func runNext(waitingAtMost microseconds: Int64?) {
    var pointer: UnsafeMutableRawPointer?
    if xQueueReceive(queue, &pointer, Self.ticks(microseconds)) == 1, let pointer {
      Unmanaged<Job>.fromOpaque(pointer).takeRetainedValue().action()
    }
  }

  /// FreeRTOS counts in ticks. Rounded up, so that a timer never runs too early.
  private static func ticks(_ microseconds: Int64?) -> TickType_t {
    guard let microseconds else { return TickType_t.max }
    let perTick = 1_000_000 / Int64(configTICK_RATE_HZ)
    return TickType_t(clamping: (microseconds + perTick - 1) / perTick)
  }
}
