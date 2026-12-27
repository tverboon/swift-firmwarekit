#pragma once

// Matter has only C++ functions. These few C functions are what Swift needs.

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef enum {
    MATTER_READY_TO_PAIR,
    MATTER_PAIRING,
    MATTER_PAIRED,
    MATTER_PAIRING_FAILED,
    MATTER_CONNECTED,
    MATTER_DISCONNECTED,
    // The last home has removed the board. This also comes during matter_unpair.
    MATTER_REMOVED,
} matter_event_t;

// Matter calls these on its own task.
typedef struct {
    // A home has switched the light with this ID.
    void (*light_changed)(uint16_t id, void *context);
    // Someone wants to know which accessory this is, or knows it now.
    void (*identify)(uint16_t id, bool is_active, void *context);
    void (*event)(matter_event_t event, void *context);
} matter_callbacks_t;

// First create Matter, then add the accessories, and then start it. These return false if they fail.
bool matter_create(matter_callbacks_t callbacks, void *context);
bool matter_start(void);

// These return the ID of the new accessory, or 0 if there is no room for it.
uint16_t matter_add_light(void);
uint16_t matter_add_temperature_sensor(void);

// The functions below can be used from any task, after the start.

bool matter_light_is_on(uint16_t id);
// Tell every home the new value. These return false if they fail.
bool matter_send_light(uint16_t id, bool is_on);
bool matter_send_temperature(uint16_t id, int16_t hundredths);
bool matter_send_unknown_temperature(uint16_t id);

// Removes every home and the network, and restarts the board a moment later.
void matter_unpair(void);

// The digits to type in an app, or NULL if Matter has none.
const char *matter_pairing_code(void);

#ifdef __cplusplus
}
#endif
