import FirmwareKit

/// A message with all kinds of values, as a program could define it.
enum TestMessage: Packable, BluetoothValue, Equatable {
  case reading(Reading)
  case setLight(Bool)
  case setName(String, color: Color?)
  case history([Reading])

  struct Reading: Packable, Equatable, Sendable {
    var temperature: Float
    var uptime: UInt32

    init(temperature: Float, uptime: UInt32) {
      self.temperature = temperature
      self.uptime = uptime
    }

    init(from reader: inout ByteReader) throws(UnpackError) {
      temperature = try reader.read()
      uptime = try reader.read()
    }

    func pack(into writer: inout ByteWriter) {
      writer.write(temperature)
      writer.write(uptime)
    }
  }

  enum Color: UInt8, Packable {
    case red = 1
    case green = 2
  }

  init(from reader: inout ByteReader) throws(UnpackError) {
    switch try reader.read(UInt8.self) {
    case 1: self = .reading(try reader.read())
    case 2: self = .setLight(try reader.read())
    case 3: self = .setName(try reader.read(), color: try reader.read())
    case 4: self = .history(try reader.read())
    default: throw .unknownCase
    }
  }

  func pack(into writer: inout ByteWriter) {
    switch self {
    case .reading(let reading):
      writer.write(UInt8(1))
      writer.write(reading)
    case .setLight(let isOn):
      writer.write(UInt8(2))
      writer.write(isOn)
    case .setName(let name, let color):
      writer.write(UInt8(3))
      writer.write(name)
      writer.write(color)
    case .history(let readings):
      writer.write(UInt8(4))
      writer.write(readings)
    }
  }
}
