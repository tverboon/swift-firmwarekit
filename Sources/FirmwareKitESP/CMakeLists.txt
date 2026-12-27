# Users of FirmwareKitESP also need these C headers, because Swift reads CESP.h when they import FirmwareKitESP.
idf_component_register(
    SRCS /dev/null
    INCLUDE_DIRS include
    REQUIRES FirmwareKit bt esp_driver_gpio esp_driver_tsens esp_event esp_http_client esp_netif esp_timer esp_wifi lwip mbedtls nvs_flash
    PRIV_REQUIRES idf_swift
)

swift_module(FirmwareKitESP
    SRCS
        ESPBluetoothDriver.swift
        ESPJobQueue.swift
        ESPLock.swift
        ESPTCPDriver.swift
        ESPTCPListeningSocket.swift
        ESPTCPSocket.swift
        ESPTaskDriver.swift
        ESPTimeDriver.swift
        ESPWebClient.swift
        ESPWiFiDriver.swift
        GATTServer.swift
        Led.swift
        OutputPin.swift
        Support.swift
        TemperatureSensor.swift
)
