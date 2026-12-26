import CESP
import FirmwareKit

/// `@unchecked`, because the compiler does not know that all tasks can use a FreeRTOS mutex safely.
final class ESPLock: Lock, @unchecked Sendable {
  private let mutex: QueueHandle_t

  init() {
    guard let mutex = xQueueCreateMutex(1) else { fail("cannot create mutex") }
    self.mutex = mutex
  }

  deinit { vQueueDelete(mutex) }

  func lock() { xQueueSemaphoreTake(mutex, TickType_t.max) }
  func unlock() { xQueueGenericSend(mutex, nil, 0, 0) }
}
