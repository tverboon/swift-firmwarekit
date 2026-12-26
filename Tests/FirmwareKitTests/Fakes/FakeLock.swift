import Testing

@testable import FirmwareKit

/// Checks that the lock is used in the right order.
final class FakeLock: Lock, @unchecked Sendable {
  private(set) var isLocked = false
  private(set) var uses = 0

  func lock() {
    #expect(!isLocked, "the lock is already locked")
    isLocked = true
    uses += 1
  }

  func unlock() {
    #expect(isLocked, "the lock is not locked")
    isLocked = false
  }
}
