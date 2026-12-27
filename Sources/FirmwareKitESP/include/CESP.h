#pragma once

// First, because the rest depends on these settings.
#include "sdkconfig.h"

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
#include "esp_event.h"
#include "esp_http_client.h"
#include "esp_mac.h"
#include "esp_netif.h"
#include "esp_netif_sntp.h"
#include "esp_timer.h"
#include "esp_wifi.h"
#include "lwip/netdb.h"
#include "lwip/sockets.h"
#include "mdns.h"
#include "nvs_flash.h"

#if CONFIG_MBEDTLS_CERTIFICATE_BUNDLE
#include "esp_crt_bundle.h"
#endif

#if CONFIG_BT_NIMBLE_ENABLED
#include "host/ble_hs.h"
#include "host/util/util.h"
#include "nimble/nimble_port.h"
#include "nimble/nimble_port_freertos.h"
#include "services/gap/ble_svc_gap.h"
#include "services/gatt/ble_svc_gatt.h"
#endif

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

// Lets the web client check servers with the list of certificates in ESP-IDF. Without that list, it
// refuses every https address.
static inline void use_certificate_list(esp_http_client_config_t *config) {
#if CONFIG_MBEDTLS_CERTIFICATE_BUNDLE
    config->crt_bundle_attach = esp_crt_bundle_attach;
#endif
}

#if CONFIG_BT_NIMBLE_ENABLED

// Swift 6 does not allow changes to the global ble_hs_cfg. Call this before NimBLE runs.
static inline void nimble_set_callbacks(ble_hs_sync_fn *on_sync, ble_hs_reset_fn *on_reset) {
    ble_hs_cfg.sync_cb = on_sync;
    ble_hs_cfg.reset_cb = on_reset;
}

// In NimBLE, os_mbuf_append is a macro, which Swift cannot import.
static inline int mbuf_append(struct os_mbuf *buffer, const void *bytes, uint16_t count) {
    return os_mbuf_append(buffer, bytes, count);
}

#endif
