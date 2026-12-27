/// A value that can be turned into bytes, and back.
///
/// Write and read the same fields in the same order:
///
/// ```swift
/// struct Measurement: Packable {
///   var celsius: Float
///   var uptime: UInt32
///
///   init(from reader: inout ByteReader) throws(UnpackError) {
///     celsius = try reader.read()
///     uptime = try reader.read()
///   }
///
///   func pack(into writer: inout ByteWriter) {
///     writer.write(celsius)
///     writer.write(uptime)
///   }
/// }
/// ```
///
/// The bytes contain only the values, without names or types. So the sender and the receiver must
/// have the same fields in the same order. If they do not, the values can be wrong without an error.
///
/// An enum starts with a number for its case. Choose the numbers yourself, and never use an old
/// number for something else:
///
/// ```swift
/// enum Message: Packable {
///   case measurement(Measurement)
///   case setLight(Bool)
///
///   init(from reader: inout ByteReader) throws(UnpackError) {
///     switch try reader.read(UInt8.self) {
///     case 1: self = .measurement(try reader.read())
///     case 2: self = .setLight(try reader.read())
///     default: throw .unknownCase
///     }
///   }
///
///   func pack(into writer: inout ByteWriter) {
///     switch self {
///     case .measurement(let measurement):
///       writer.write(UInt8(1))
///       writer.write(measurement)
///     case .setLight(let isOn):
///       writer.write(UInt8(2))
///       writer.write(isOn)
///     }
///   }
/// }
/// ```
///
/// An enum with raw values, such as `enum Color: UInt8, Packable`, needs no code at all.
///
/// `Int` and `UInt` are not `Packable`, because their size depends on the chip. Choose a type with
/// a fixed size, such as `Int32`.
public protocol Packable {
  /// Reads the value. Throws if the bytes are not a valid value.
  init(from reader: inout ByteReader) throws(UnpackError)

  /// Writes everything that `init(from:)` reads, in the same order.
  func pack(into writer: inout ByteWriter)
}
