import Testing

@testable import FirmwareKit

/// A radio with room for three devices. It does nothing by itself: the test decides what happens.
final class FakeBluetoothDriver: BluetoothDriver {
  struct Broadcast: Equatable {
    let bytes: [UInt8]
    let isConnectable: Bool
  }

  private(set) var broadcast: Broadcast?
  private(set) var connections = 0
  /// How often there was no free connection.
  private(set) var refusals = 0
  /// The IDs of all characteristics of which the devices got the new value, in order.
  private(set) var updates: [[UInt8]] = []
  /// Set this to let the next connectable broadcast fail.
  var nextError: BluetoothError?
  private var isReady = false
  private var onEvent: (BluetoothDriverEvent) -> Void = { _ in }

  func start(
    name: String, services: [BluetoothService], _ onEvent: @escaping (BluetoothDriverEvent) -> Void
  ) {
    self.onEvent = onEvent
  }

  func broadcast(_ bytes: [UInt8], isConnectable: Bool) throws(BluetoothError) {
    #expect(isReady, "the radio is not ready")
    if isConnectable {
      if let error = nextError {
        nextError = nil
        throw error
      }
      if connections == 3 {
        refusals += 1
        throw .noFreeConnection
      }
    }
    broadcast = Broadcast(bytes: bytes, isConnectable: isConnectable)
  }

  func sendUpdate(of characteristic: AnyCharacteristic) {
    #expect(isReady, "the radio is not ready")
    updates.append(characteristic.id)
  }

  // MARK: - What the radio reports

  func becomeReady() {
    isReady = true
    onEvent(.ready)
  }

  func stopWithError() {
    isReady = false
    broadcast = nil
    connections = 0
    onEvent(.stopped)
  }

  func connectDevice() {
    #expect(broadcast?.isConnectable == true, "devices cannot connect now")
    connections += 1
    broadcast = nil
    onEvent(.broadcastEnded)
  }

  func disconnectDevice() {
    connections -= 1
    onEvent(.connectionEnded)
  }
}
