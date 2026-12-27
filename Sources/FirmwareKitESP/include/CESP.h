#pragma once

#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/time.h>
#include <time.h>

#include "freertos/FreeRTOS.h"
#include "freertos/queue.h"
#include "freertos/task.h"
#include "driver/gpio.h"
#include "driver/temperature_sensor.h"
#include "esp_crt_bundle.h"
#include "esp_event.h"
#include "esp_http_client.h"
#include "esp_mac.h"
#include "esp_netif.h"
#include "esp_netif_sntp.h"
#include "esp_timer.h"
#include "esp_wifi.h"
#include "host/ble_hs.h"
#include "host/util/util.h"
#include "lwip/netdb.h"
#include "lwip/sockets.h"
#include "mdns.h"
#include "nimble/nimble_port.h"
#include "nimble/nimble_port_freertos.h"
#include "nvs_flash.h"
#include "sdkconfig.h"
#include "services/gap/ble_svc_gap.h"
#include "services/gatt/ble_svc_gatt.h"

// Swift cannot import the WIFI_INIT_CONFIG_DEFAULT macro.
static inline esp_err_t wifi_init_default(void) {
    wifi_init_config_t config = WIFI_INIT_CONFIG_DEFAULT();
    return esp_wifi_init(&config);
}

// The address of errno. Swift cannot use errno itself, because each task has its own.
extern int *__errno(void);

// Call this directly after the function that failed.
static inline int last_socket_error(void) {
    return *__errno();
}

// Swift 6 does not allow changes to the global ble_hs_cfg. Call this before NimBLE runs.
static inline void nimble_set_callbacks(ble_hs_sync_fn *on_sync, ble_hs_reset_fn *on_reset) {
    ble_hs_cfg.sync_cb = on_sync;
    ble_hs_cfg.reset_cb = on_reset;
}

// In NimBLE, os_mbuf_append is a macro, which Swift cannot import.
static inline int mbuf_append(struct os_mbuf *buffer, const void *bytes, uint16_t count) {
    return os_mbuf_append(buffer, bytes, count);
}
