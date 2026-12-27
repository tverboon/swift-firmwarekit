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

A third module, `FirmwareKitMatter`, offers lights and sensors to [Apple Home](#matter-and-apple-home) and other apps that support Matter.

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
    version: "0.9.0"
  FirmwareKitESP:
    git: https://github.com/tverboon/swift-firmwarekit.git
    path: Sources/FirmwareKitESP
    version: "0.9.0"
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

## Matter and Apple Home

With `FirmwareKitMatter`, your board offers accessories to Apple Home, and to other apps that support Matter. This board has two, a light and a temperature sensor:

```swift
import FirmwareKit
import FirmwareKitESP
import FirmwareKitMatter

@_cdecl("app_main")
func main() {
  WorkQueue.start(with: ESPTaskDriver())
  let led = Led(gpioPin: 15, activeLow: true)
  let chip = TemperatureSensor()

  let light = MatterLight()
  let sensor = MatterTemperatureSensor()
  let matter = MatterManager(accessories: [light, sensor])
  print("Pairing code: \(matter.pairingCode)")

  // Someone switched the light in an app. This also runs at the start, with the saved state.
  light.onReceive { isOn in led.set(on: isOn) }
  matter.onEvent { event in print(event) }

  // Tells every home the temperature.
  WorkQueue.main.every(milliseconds: 10_000) { sensor.celsius = chip.read() }

  WorkQueue.main.runForever()
}
```

There is no Wi-Fi password in this program: the phone gives it to the board while pairing. For Apple Home you need an iPhone with iOS 18 or later. A home hub is only needed for more, such as automations.

### Add it to your project

Start with the new project above. The first build downloads 110 MB, because Matter is large.

**`main/idf_component.yml`**: add the third module.

```yaml
  FirmwareKitMatter:
    git: https://github.com/tverboon/swift-firmwarekit.git
    path: Sources/FirmwareKitMatter
    version: "0.9.0"
```

**`main/CMakeLists.txt`**: add `FirmwareKitMatter` after `FirmwareKitESP`.

**`sdkconfig.defaults`**: remove the line with `CONFIG_PARTITION_TABLE_SINGLE_APP_LARGE`, and add these.

```ini
# Matter needs more room than the standard tables have.
CONFIG_PARTITION_TABLE_CUSTOM=y
CONFIG_COMPILER_OPTIMIZATION_SIZE=y

# The phone uses Bluetooth to pair. After that, Matter turns it off.
CONFIG_BT_ENABLED=y
CONFIG_BT_NIMBLE_ENABLED=y

# Matter uses IPv6, with an address for each home.
CONFIG_LWIP_IPV6_AUTOCONFIG=y
CONFIG_LWIP_IPV6_NUM_ADDRESSES=6
CONFIG_LWIP_HOOK_IP6_ROUTE_DEFAULT=y
CONFIG_LWIP_HOOK_ND6_GET_GW_DEFAULT=y

# Only one mDNS can run at a time, so Matter uses the one of ESP-IDF.
CONFIG_USE_MINIMAL_MDNS=n

# There is no room for a second app, so no updates over the network.
CONFIG_ENABLE_OTA_REQUESTOR=n
```

**`partitions.csv`**: create this file next to `sdkconfig.defaults`.

```csv
# Name,   Type, SubType, Offset, Size
nvs,      data, nvs,     0x9000, 0x10000
phy_init, data, phy,     ,       0x1000
factory,  app,  factory, ,       3M
```

This program is 1.9 MB, together with Wi-Fi and Bluetooth. More than 150 KB of memory stays free while pairing, and about 200 KB after that.

### Pair and remove

- **Pair:** add an accessory in the Home app, and type the pairing code. You can do this until 15 minutes after the board starts. After that, start it again. The app warns that the accessory is not certified, because the board uses the test ID of Matter.
- **Only for yourself:** every board with this test ID has the same pairing code, and everyone can look it up. So do not sell it like this.
- **Remove:** on an iPhone, delete the board in Settings > General > Matter > Accessories, and choose Remove From All Services. The board then starts again, ready to pair. Removing it only in the Home app is not enough, because the iPhone has a second connection of its own.
- **Without the phone:** `matter.unpair()` ends the pairing with every home, for example after someone holds a button. You also need it if an app no longer shows the board, but the board does not accept the pairing code: then it is still in a home.
- **The order counts:** homes remember an accessory by its place in the list, so add new accessories at the end.
- **Do not combine it** with `WiFiManager` or `BluetoothManager`, because Matter uses both radios itself. Other parts do work, such as `ESPWebClient`, `SystemClock` and `MessageServer`. Wait for `.connected` before you use the network.
- **`LocalNetwork` works too, but Matter chooses the name** of the board, such as `A0B1C2D3E4F5.local`. Use `onNameChange` to know it.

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
.package(url: "https://github.com/tverboon/swift-firmwarekit.git", from: "0.9.0")
```

An app can also connect to a `MessageServer`, with Apple's Network framework. Then use `ByteWriter` and `MessageReader` for the messages, and send `Heartbeat.bytes` every 10 seconds.

`swift test` runs all unit tests, without a board and without waiting. They use fake drivers for the radio, the clock and the tasks. You can find those in `Tests/FirmwareKitTests`.

## Other chips

`FirmwareKit` knows the hardware only through small protocols: `TaskDriver`, `WiFiDriver`, `BluetoothDriver`, `TimeDriver`, `TCPDriver`, `LocalNetworkDriver` and `WebClient`. For another chip, write a module that implements the ones you need.

## License

FirmwareKit is an independent project. It is not made or supported by Apple, Espressif or Seeed Studio.

Apache 2.0, see [LICENSE](LICENSE). The CMake function `swift_module()` is based on Espressif's [`idf_swift`](https://components.espressif.com/components/espressif/idf_swift), which has the same license.
