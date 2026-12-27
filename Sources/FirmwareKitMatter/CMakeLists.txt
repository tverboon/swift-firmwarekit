# Matter for programs that use FirmwareKit. A separate component, because Matter is a large download.
idf_component_register(
    SRCS CMatter.cpp
    INCLUDE_DIRS include
    REQUIRES FirmwareKit
    PRIV_REQUIRES idf_swift FirmwareKitESP
)

# Matter also gives its C++ options to the components that use it, but Swift does not know them.
idf_component_get_property(matter espressif__esp_matter COMPONENT_LIB)
get_target_property(options ${matter} INTERFACE_COMPILE_OPTIONS)
set(cxx_options "")
foreach(option IN LISTS options)
    string(REPLACE ">" "$<ANGLE-R>" option "${option}")
    list(APPEND cxx_options "$<$<COMPILE_LANGUAGE:CXX>:${option}>")
endforeach()
set_target_properties(${matter} PROPERTIES INTERFACE_COMPILE_OPTIONS "${cxx_options}")

swift_module(FirmwareKitMatter SRCS ESPMatterDriver.swift)
