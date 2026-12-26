/// The time since the board started.
public enum Uptime {
  public static var microseconds: Int64 { WorkQueue.driver.microseconds }
  public static var seconds: UInt32 { UInt32(microseconds / 1_000_000) }
}
