# FirmwareKit

Building blocks for firmware in Embedded Swift, with an API that feels like the ones from Apple: closures, clear types, and no C in your own code.

This is a complete program. The LED blinks while the board connects to Wi-Fi, and then the board prints the local time:

```swift
import FirmwareKit
import FirmwareKitESP

@_cdecl("app_main")
func main() {
  WorkQueue.start(with: ESPTaskDriver())

  // The LED of the XIAO ESP32-C6, and the time zone of Central Europe with summer time.
  let led = Led(gpioPin: 15, activeLow: true)
  let clock = SystemClock(timeZone: "CET-1CEST,M3.5.0,M10.5.0/3")
  let wifi = WiFiManager()
  var isOnline = false

  // Blinks while connecting, and stays on when online.
  WorkQueue.main.every(milliseconds: 200) {
    if isOnline { led.set(on: true) } else { led.toggle() }
  }

  wifi.onEvent { event in
    print(event)
    isOnline = event.isConnected
    if isOnline { clock.update() }
  }

  clock.onUpdate { date in
    print("It is \(clock.localTime(at: date))")
  }

  wifi.connect(to: WiFiNetwork(ssid: "YourNetwork", password: "YourPassword"))
  WorkQueue.main.runForever()
}
```

All closures run one at a time, so they can share `isOnline` without a lock. If the connection is lost, the LED blinks again until Wi-Fi is back.

There are two modules:

- **`FirmwareKit`** is plain Swift. It contains all the logic, so you can also use and test it on a Mac.
- **`FirmwareKitESP`** connects it to ESP-IDF, the software of Espressif for the ESP32.

> [!NOTE]
> This is a young project, and the API can still change. It is tested only on a Seeed Studio XIAO ESP32-C6, with ESP-IDF 6.1.1 and Swift 6.4.4.

## What is in it

| | `FirmwareKit` | `FirmwareKitESP` |
|---|---|---|
| Timers, background work | `WorkQueue.main`, `WorkQueue.background` | `ESPTaskDriver` |
| Sharing values between tasks | `MainOnly`, `MainInbox`, `Protected` | |
| Wi-Fi that reconnects by itself | `WiFiManager` | `ESPWiFiDriver` |
| Bluetooth Low Energy | `BluetoothManager`, `Characteristic` | `ESPBluetoothDriver` |
| Date and local time | `SystemClock`, `Timestamp`, `DateTime` | `ESPTimeDriver` |
| Web requests | `WebClient` | `ESPWebClient` |
| A name on the local network, and finding other devices | `LocalNetwork` | `ESPLocalNetworkDriver` |
| TCP server and client | `TCPListener`, `TCPClient`, `TCPConnection` | `ESPTCPDriver` |
| Values as bytes, to send or store | `Packable`, `ByteWriter`, `ByteReader` | |
| Messages over TCP | `MessageServer`, `MessageClient` | `ESPTCPDriver` |
| Messages in another stream of bytes | `MessageReader`, `ByteWriter`, `Heartbeat` | |
| Hardware | | `Led`, `OutputPin`, `TemperatureSensor` |

### You only pay for what you use

A part that your program does not use takes no space in it. This is what the larger parts cost, measured on an ESP32-C6:

| | Size of the program |
|---|---|
| Wi-Fi, timers and an LED | 950 KB, almost all of it ESP-IDF |
| Bluetooth | + 420 KB, and 30 KB of memory |
| Web requests | + 220 KB, or 150 KB without the list of trusted certificates |
| `LocalNetwork` | + 80 KB |

Bluetooth is off until you turn it on in `sdkconfig.defaults`. If you only use plain `http://` addresses, `CONFIG_MBEDTLS_CERTIFICATE_BUNDLE=n` leaves out the list of certificates. Every `https://` address is then refused.

## Start a new project

You need [ESP-IDF](https://docs.espressif.com/projects/esp-idf/), and a Swift toolchain from [swift.org](https://www.swift.org/install/) that comes first in your `PATH`. The Swift in Xcode cannot build for these chips.

Create these five files.

**`CMakeLists.txt`**

```cmake
cmake_minimum_required(VERSION 3.29)

include($ENV{IDF_PATH}/tools/cmake/project.cmake)
idf_build_set_property(MINIMAL_BUILD ON)
project(my_project)
```

**`sdkconfig.defaults`**

```ini
CONFIG_IDF_TARGET="esp32c6"
CONFIG_ESPTOOLPY_FLASHSIZE_4MB=y
CONFIG_ESP_CONSOLE_USB_SERIAL_JTAG=y

# Room for an app of 1.5 MB. Wi-Fi, Bluetooth and web requests together need a bit more:
# then use your own partition table.
CONFIG_PARTITION_TABLE_SINGLE_APP_LARGE=y

# Your closures run on the main task.
CONFIG_ESP_MAIN_TASK_STACK_SIZE=8192

# Remove the # of these two lines if you want to use Bluetooth.
# CONFIG_BT_ENABLED=y
# CONFIG_BT_NIMBLE_ENABLED=y

# Web requests refuse expired certificates.
CONFIG_MBEDTLS_HAVE_TIME_DATE=y
```

**`main/idf_component.yml`**

```yaml
dependencies:
  espressif/idf_swift: "^1.0.1"
  FirmwareKit:
    git: https://github.com/tverboon/swift-firmwarekit.git
    path: Sources/FirmwareKit
    version: "0.8.0"
  FirmwareKitESP:
    git: https://github.com/tverboon/swift-firmwarekit.git
    path: Sources/FirmwareKitESP
    version: "0.8.0"
```

**`main/CMakeLists.txt`**

```cmake
idf_component_register(SRCS /dev/null PRIV_REQUIRES idf_swift FirmwareKit FirmwareKitESP)

swift_module(App
    SRCS
        Main.swift
)
```

**`main/Main.swift`**

```swift
import FirmwareKit
import FirmwareKitESP

@_cdecl("app_main")
func main() {
  print("Hello from Swift!")
  WorkQueue.start(with: ESPTaskDriver())

  // The LED of the XIAO ESP32-C6. It is on when the pin is LOW.
  let led = Led(gpioPin: 15, activeLow: true)
  WorkQueue.main.every(milliseconds: 500) { led.toggle() }

  WorkQueue.main.runForever()
}
```

Then build it and put it on the board:

```sh
idf.py build
idf.py -p <port> flash monitor
```

If the LED blinks, everything works. Then try the program at the top of this page, with the name and password of your Wi-Fi network.

## Good to know

- **Start with `WorkQueue.start(with:)` and end with `WorkQueue.main.runForever()`.** All your closures run on the main task, one at a time, so they can share variables.
- **Never wait on the main task.** Use `WorkQueue.main.after`, or `WorkQueue.background.async { } then: { }` for work that takes long.
- **After a change in `sdkconfig.defaults`**, delete the file `sdkconfig` and build again.
- **Encrypted web requests need the date**, to check the certificate of the server. Use `SystemClock` first.
- **Bluetooth has no pairing.** Everyone nearby can read your values, and change them if you use `isWritable: true`.
- **TCP has no encryption and no password.** Everyone on your network can connect to a `TCPListener` or a `MessageServer`.
- **A name such as `lamp-3fa2.local`** comes from `LocalNetwork(name: "lamp")`. The code at the end is different for each board, so all your boards can have the same program.
- **Import both modules.** Embedded Swift needs that when you use a type indirectly.

## On the Mac

`FirmwareKit` is a normal Swift package. An app can use the same `BluetoothValue` types as the board:

```swift
.package(url: "https://github.com/tverboon/swift-firmwarekit.git", from: "0.8.0")
```

An app can also connect to a `MessageServer`, with Apple's Network framework. Then use `ByteWriter` and `MessageReader` for the messages, and send `Heartbeat.bytes` every 10 seconds.

`swift test` runs all unit tests, without a board and without waiting. They use fake drivers for the radio, the clock and the tasks. You can find those in `Tests/FirmwareKitTests`.

## Other chips

`FirmwareKit` knows the hardware only through small protocols: `TaskDriver`, `WiFiDriver`, `BluetoothDriver`, `TimeDriver`, `TCPDriver`, `LocalNetworkDriver` and `WebClient`. For another chip, write a module that implements the ones you need.

## License

FirmwareKit is an independent project. It is not made or supported by Apple, Espressif or Seeed Studio.

Apache 2.0, see [LICENSE](LICENSE). The CMake function `swift_module()` is based on Espressif's [`idf_swift`](https://components.espressif.com/components/espressif/idf_swift), which has the same license.
