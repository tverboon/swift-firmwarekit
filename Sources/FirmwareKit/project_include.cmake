# swift_module(<name> SRCS <files> [BRIDGING_HEADER <header>])
#
# Makes the current ESP-IDF component a Swift module that others can import. Espressif's own
# function is made for one module: it also gives its settings and C header to all users.
#
# Based on idf_component_register_swift() from Espressif's idf_swift (Apache License 2.0).
# Changed for FirmwareKit: supports several modules, keeps the settings inside each module, makes
# the bridging header optional, and uses Swift 6 mode.
function(swift_module name)
    cmake_parse_arguments(ARG "" "BRIDGING_HEADER" "SRCS" ${ARGN})
    set(modules ${CMAKE_BINARY_DIR}/swiftmodules)
    extract_riscv_flags(arch_flags)  # from idf_swift

    set(header_flags "")
    if(ARG_BRIDGING_HEADER)
        set(header_flags "-pch-output-dir ${CMAKE_CURRENT_BINARY_DIR}/pch -import-bridging-header ${ARG_BRIDGING_HEADER}")
    endif()

    set_target_properties(${COMPONENT_LIB} PROPERTIES
        COMPILE_OPTIONS ""  # these are for C
        Swift_MODULE_NAME ${name}
        Swift_MODULE_DIRECTORY ${modules})

    # Swift 6 mode checks that tasks do not use the same data at the same time.
    # Swift does not pass its own -D flags on to C headers, and some need ESP_PLATFORM.
    target_compile_options(${COMPONENT_LIB} PRIVATE "$<$<COMPILE_LANGUAGE:Swift>:SHELL:
        -target riscv32-none-none-eabi
        ${arch_flags}
        -swift-version 6
        -enable-experimental-feature Embedded
        -wmo
        -parse-as-library
        -Osize
        -Xfrontend -function-sections
        -Xcc -fno-pic
        -Xcc -fno-pie
        -Xcc -DESP_PLATFORM
        -I ${modules}
        ${header_flags}
    >")
    target_sources(${COMPONENT_LIB} PRIVATE ${ARG_SRCS})

    # The linker does not know this section.
    add_custom_command(TARGET ${COMPONENT_LIB} POST_BUILD
        COMMAND ${CMAKE_OBJCOPY} --remove-section .swift_modhash
                $<TARGET_FILE:${COMPONENT_LIB}> $<TARGET_FILE:${COMPONENT_LIB}>)
endfunction()
