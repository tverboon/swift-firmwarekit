import Testing

@testable import FirmwareKit

extension WorkQueueTests {
  @Test func anInboxGivesAllValuesAtOnce() {
    var deliveries: [[Int]] = []
    let inbox = MainInbox<Int> { deliveries.append($0) }
    // Much more than the number of closures that can wait in the main queue.
    for number in 1...50 { #expect(inbox.add(number)) }
    #expect(deliveries.isEmpty, "add must not run the closure immediately")
    driver.run(milliseconds: 1)
    #expect(deliveries == [Array(1...50)])

    inbox.add(51)
    driver.run(milliseconds: 1)
    #expect(deliveries.count == 2)
    #expect(deliveries.last == [51])
  }

  @Test func anInboxTakesValuesFromTheBackground() {
    var received: [Int] = []
    let inbox = MainInbox<Int> { received += $0 }
    WorkQueue.background.async { inbox.add(1) } then: { _ in }
    driver.run(milliseconds: 1)
    #expect(received == [1])
  }

  @Test func aFullInboxRefusesValues() {
    var received: [Int] = []
    let inbox = MainInbox<Int>(maximumCount: 2) { received += $0 }
    #expect(inbox.add(1))
    #expect(inbox.add(2))
    #expect(!inbox.add(3))
    driver.run(milliseconds: 1)
    #expect(received == [1, 2])
    #expect(inbox.add(4), "there must be room again")
  }

  @Test func aValueAddedDuringADeliveryComesNext() {
    var deliveries: [[Int]] = []
    var inbox: MainInbox<Int>?
    inbox = MainInbox<Int> { values in
      deliveries.append(values)
      if values == [1] { inbox?.add(2) }
    }
    inbox?.add(1)
    driver.run(milliseconds: 1)
    #expect(deliveries == [[1], [2]])
    inbox = nil
  }
}
