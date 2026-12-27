# Users of FirmwareKitESP also need these C headers, because Swift reads CESP.h when they import FirmwareKitESP.
idf_component_register(
    SRCS /dev/null
    INCLUDE_DIRS include
    REQUIRES FirmwareKit bt esp_driver_gpio esp_driver_tsens esp_event esp_http_client esp_netif esp_timer esp_wifi lwip mbedtls mdns nvs_flash
    # The mdns component does not build without console. It uses no space in the program.
    PRIV_REQUIRES idf_swift console
)

# Bluetooth is optional.
if(CONFIG_BT_NIMBLE_ENABLED)
    set(bluetooth ESPBluetoothDriver.swift GATTServer.swift)
else()
    set(bluetooth BluetoothTurnedOff.swift)
endif()

swift_module(FirmwareKitESP
    SRCS
        ${bluetooth}
        ESPJobQueue.swift
        ESPLocalNetworkDriver.swift
        ESPLock.swift
        ESPTCPDriver.swift
        ESPTCPListeningSocket.swift
        ESPTCPSocket.swift
        ESPTaskDriver.swift
        ESPTimeDriver.swift
        ESPWebClient.swift
        ESPWiFiDriver.swift
        Led.swift
        OutputPin.swift
        Support.swift
        TemperatureSensor.swift
)
