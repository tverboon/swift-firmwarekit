/// What `MatterManager` tells your program.
public enum MatterEvent: Sendable, CustomStringConvertible {
  /// An app can add the board to a home now, with the pairing code.
  ///
  /// This ends after 15 minutes, to keep others out. Start the board again if it is not paired by
  /// then. The event also comes if someone shares a paired board with another home.
  case readyToPair
  /// An app has found the board, and is adding it to a home.
  case pairing
  /// The board is in a home. This can come more than once, because a board can be in several homes.
  case paired
  /// For example because the phone was too far away. The board can be paired again.
  case pairingFailed
  /// The board is on the network.
  case connected
  /// The board has lost the network. It connects again by itself.
  case disconnected
  /// The last home has removed the board. After your closure, `MatterManager` calls `unpair()`, so
  /// that the board can be paired again.
  ///
  /// This does not come if you call `unpair()` yourself.
  case removed

  public var description: String {
    switch self {
    case .readyToPair: return "Matter: ready to pair"
    case .pairing: return "Matter: pairing"
    case .paired: return "Matter: paired"
    case .pairingFailed: return "Matter: pairing failed"
    case .connected: return "Matter: connected"
    case .disconnected: return "Matter: disconnected"
    case .removed: return "Matter: removed from the last home"
    }
  }
}
