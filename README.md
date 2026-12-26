# FirmwareKit

Building blocks for firmware in Embedded Swift, with an API that feels like the ones from Apple: closures, clear types, and no C in your own code.

```swift
WorkQueue.main.every(milliseconds: 500) { led.toggle() }

wifi.onEvent { event in print(event) }
wifi.connect(to: WiFiNetwork(ssid: "YourNetwork", password: "YourPassword"))
```

There are two modules:

- **`FirmwareKit`** is plain Swift. It contains all the logic, so you can also use and test it on a Mac.
- **`FirmwareKitESP`** connects it to ESP-IDF, the software of Espressif for the ESP32.

> [!NOTE]
> This is a young project, and the API can still change. It is tested only on a Seeed Studio XIAO ESP32-C6, with ESP-IDF 6.1.1 and Swift 6.4.4.

## What is in it

| | `FirmwareKit` | `FirmwareKitESP` |
|---|---|---|
| Timers, background work | `WorkQueue.main`, `WorkQueue.background` | `ESPTaskDriver` |
| Sharing values between tasks | `MainOnly`, `Protected` | |
| Wi-Fi that reconnects by itself | `WiFiManager` | `ESPWiFiDriver` |
| Bluetooth Low Energy | `BluetoothManager`, `Characteristic` | `ESPBluetoothDriver` |
| Date and local time | `SystemClock`, `Timestamp`, `DateTime` | `ESPTimeDriver` |
| Web requests | `WebClient` | `ESPWebClient` |
| Hardware | | `Led`, `OutputPin`, `TemperatureSensor` |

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

# FirmwareKitESP needs Bluetooth to compile, even if you do not use it.
CONFIG_BT_ENABLED=y
CONFIG_BT_NIMBLE_ENABLED=y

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
    version: "0.2.0"
  FirmwareKitESP:
    git: https://github.com/tverboon/swift-firmwarekit.git
    path: Sources/FirmwareKitESP
    version: "0.2.0"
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
  WorkQueue.start(with: ESPTaskDriver())

  // The LED of the XIAO ESP32-C6. It is on when the pin is LOW.
  let led = Led(gpioPin: 15, activeLow: true)
  WorkQueue.main.every(milliseconds: 500) { led.toggle() }

  let wifi = WiFiManager()
  wifi.onEvent { event in print(event) }
  wifi.connect(to: WiFiNetwork(ssid: "YourNetwork", password: "YourPassword"))

  WorkQueue.main.runForever()
}
```

Then build it and put it on the board:

```sh
idf.py build
idf.py -p <port> flash monitor
```

## Good to know

- **Start with `WorkQueue.start(with:)` and end with `WorkQueue.main.runForever()`.** All your closures run on the main task, one at a time, so they can share variables.
- **Never wait on the main task.** Use `WorkQueue.main.after`, or `WorkQueue.background.async { } then: { }` for work that takes long.
- **Web requests need the date**, to check the certificate of the server. Use `SystemClock` first.
- **Bluetooth has no pairing.** Everyone nearby can read your values, and change them if you use `isWritable: true`.
- **Import both modules.** Embedded Swift needs that when you use a type indirectly.

## On the Mac

`FirmwareKit` is a normal Swift package. An app can use the same `BluetoothValue` types as the board:

```swift
.package(url: "https://github.com/tverboon/swift-firmwarekit.git", from: "0.2.0")
```

`swift test` runs all unit tests, without a board and without waiting. They use fake drivers for the radio, the clock and the tasks. You can find those in `Tests/FirmwareKitTests`.

## Other chips

`FirmwareKit` knows the hardware only through small protocols: `TaskDriver`, `WiFiDriver`, `BluetoothDriver`, `TimeDriver` and `WebClient`. For another chip, write a module that implements the ones you need.

## License

Apache 2.0, see [LICENSE](LICENSE). The CMake function `swift_module()` is based on Espressif's [`idf_swift`](https://components.espressif.com/components/espressif/idf_swift), which has the same license.
