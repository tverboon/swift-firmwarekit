#include "CMatter.h"

#include <app/clusters/temperature-measurement-server/CodegenIntegration.h>
#include <app/server/Server.h>
#include <esp_matter.h>
#include <setup_payload/OnboardingCodesUtil.h>

using namespace esp_matter;
using namespace chip::app::Clusters;
using namespace chip::DeviceLayer;

static matter_callbacks_t callbacks;
static void *callback_context;
static node_t *root;

static void send(matter_event_t event) { callbacks.event(event, callback_context); }

// Only called for changes by a home, because matter_send_light uses attribute::report.
static esp_err_t on_attribute(attribute::callback_type_t type, uint16_t id, uint32_t cluster, uint32_t attribute,
                              esp_matter_attr_val_t *, void *)
{
    if (type == attribute::POST_UPDATE && cluster == OnOff::Id && attribute == OnOff::Attributes::OnOff::Id) {
        callbacks.light_changed(id, callback_context);
    }
    return ESP_OK;
}

static esp_err_t on_identify(identification::callback_type_t type, uint16_t id, uint8_t, uint8_t, void *)
{
    // An effect is a request to blink in a special way, for example once to say that all is well.
    if (type != identification::EFFECT) callbacks.identify(id, type == identification::START, callback_context);
    return ESP_OK;
}

static void on_event(const ChipDeviceEvent *event, intptr_t)
{
    switch (event->Type) {
    case DeviceEventType::kCommissioningWindowOpened: send(MATTER_READY_TO_PAIR); break;
    case DeviceEventType::kCommissioningSessionStarted: send(MATTER_PAIRING); break;
    case DeviceEventType::kCommissioningComplete: send(MATTER_PAIRED); break;
    case DeviceEventType::kFailSafeTimerExpired: send(MATTER_PAIRING_FAILED); break;
    case DeviceEventType::kInterfaceIpAddressChanged:
        if (event->InterfaceIpAddressChanged.Type == InterfaceIpChangeType::kIpV4_Assigned) send(MATTER_CONNECTED);
        break;
    case DeviceEventType::kWiFiConnectivityChange:
        if (event->WiFiConnectivityChange.Result == kConnectivity_Lost) send(MATTER_DISCONNECTED);
        break;
    case DeviceEventType::kFabricRemoved:
        // A fabric is the connection with one home.
        if (chip::Server::GetInstance().GetFabricTable().FabricCount() == 0) send(MATTER_REMOVED);
        break;
    default: break;
    }
}

bool matter_create(matter_callbacks_t new_callbacks, void *context)
{
    callbacks = new_callbacks;
    callback_context = context;
    node::config_t config;
    root = node::create(&config, on_attribute, on_identify);
    return root != nullptr;
}

bool matter_start(void) { return start(on_event) == ESP_OK; }

uint16_t matter_add_light(void)
{
    endpoint::on_off_light::config_t config;
    // After a restart, the light is as it was. Without this, it always starts off.
    config.on_off_lighting.start_up_on_off = nullptr;
    endpoint_t *endpoint = endpoint::on_off_light::create(root, &config, ENDPOINT_FLAG_NONE, nullptr);
    return endpoint ? endpoint::get_id(endpoint) : 0;
}

uint16_t matter_add_temperature_sensor(void)
{
    endpoint::temperature_sensor::config_t config;
    endpoint_t *endpoint = endpoint::temperature_sensor::create(root, &config, ENDPOINT_FLAG_NONE, nullptr);
    return endpoint ? endpoint::get_id(endpoint) : 0;
}

bool matter_light_is_on(uint16_t id)
{
    lock::ScopedChipStackLock lock(portMAX_DELAY);
    esp_matter_attr_val_t value = esp_matter_invalid(nullptr);
    return attribute::get_val(id, OnOff::Id, OnOff::Attributes::OnOff::Id, &value) == ESP_OK && value.val.b;
}

bool matter_send_light(uint16_t id, bool is_on)
{
    esp_matter_attr_val_t value = esp_matter_bool(is_on);
    return attribute::report(id, OnOff::Id, OnOff::Attributes::OnOff::Id, &value) == ESP_OK;
}

// The temperature has its own function, because attribute::report does not accept it.
static bool send_temperature(uint16_t id, chip::app::DataModel::Nullable<int16_t> hundredths)
{
    lock::ScopedChipStackLock lock(portMAX_DELAY);
    return TemperatureMeasurement::SetMeasuredValue(id, hundredths) == CHIP_NO_ERROR;
}

bool matter_send_temperature(uint16_t id, int16_t hundredths)
{
    return send_temperature(id, chip::app::DataModel::MakeNullable(hundredths));
}

bool matter_send_unknown_temperature(uint16_t id) { return send_temperature(id, chip::app::DataModel::NullNullable); }

void matter_unpair(void)
{
    lock::ScopedChipStackLock lock(portMAX_DELAY);
    factory_reset();
}

const char *matter_pairing_code(void)
{
    static char code[23];
    chip::MutableCharSpan span(code, sizeof(code) - 1);
    chip::RendezvousInformationFlags flags(chip::RendezvousInformationFlag::kBLE);
    if (GetManualPairingCode(span, flags) != CHIP_NO_ERROR) return nullptr;
    code[span.size()] = 0;
    return code;
}
