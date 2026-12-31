#
# This file is part of the Pico FIDO2 distribution (https://github.com/SirMonteiro/pico-fido2),
# originally derived from Pico FIDO / Pico FIDO2 (https://github.com/polhenarejos/pico-fido).
# Copyright (c) 2025 Pol Henarejos.
# Copyright (c) 2026 SirMonteiro (unified v8.4 + OpenPGP v5.0 integration and AGPL-3.0 updates).
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU Affero General Public License as published by
# the Free Software Foundation, version 3.
#
# This program is distributed in the hope that it will be useful, but
# WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU
# Affero General Public License for more details.
#
# You should have received a copy of the GNU Affero General Public License
# along with this program. If not, see <https://www.gnu.org/licenses/>.
#

cmake_minimum_required(VERSION 3.13)

set(USB_VID 0x2E8A)
set(USB_PID 0x10FE)

set(ENABLE_PQC ON CACHE BOOL "Enable/disable PQC support" ON)
option(OPENPGP_TEST_INIT_LEGACY_PIN "Bootstrap legacy PIN/DEK format for migration tests" OFF)
option(ENABLE_ADMINLESS_MODE "Enable the non-standard Gnuk-compatible admin-less PIN mode" ON)

if(ESP_PLATFORM)
    if(NOT DEFINED ENABLE_POWER_ON_RESET)
        set(ENABLE_POWER_ON_RESET 0)
    endif()
    set(EXTRA_COMPONENT_DIRS
        src/fido2
        pico-keys-sdk/config/esp32/components/pico-keys-sdk
        pico-keys-sdk/config/esp32/components/tinycbor
        pico-keys-sdk/config/esp32/components/libcvc
    )
    if(ENABLE_PQC)
        list(APPEND EXTRA_COMPONENT_DIRS
            pico-keys-sdk/config/esp32/components/mlkem512
            pico-keys-sdk/config/esp32/components/mlkem768
            pico-keys-sdk/config/esp32/components/mlkem1024
            pico-keys-sdk/config/esp32/components/mldsa44
            pico-keys-sdk/config/esp32/components/mldsa65
            pico-keys-sdk/config/esp32/components/mldsa87
        )
    endif()
    include($ENV{IDF_PATH}/tools/cmake/project.cmake)
else()
    if(NOT ENABLE_EMULATION)
        set(PICO_USE_FASTEST_SUPPORTED_CLOCK 1)
        include(pico_sdk_import.cmake)
    endif()

    project(pico_fido2 C CXX ASM)

    set(CMAKE_C_STANDARD 11)
    set(CMAKE_CXX_STANDARD 17)

    add_executable(pico_fido2)
endif()

include(pico-keys-sdk/cmake/options.cmake)

option(NIST_STRICT "Use ML-DSA, ES384, and ES512 (plus Ed448 when EdDSA is enabled) for new credentials" OFF)
if(NIST_STRICT)
    set(ENABLE_PQC ON)
    add_compile_definitions(FIDO_NIST_STRICT=1)
    message(STATUS "NIST_STRICT credential profile: enabled")
endif()

option(ENABLE_POWER_ON_RESET "Enable/disable power cycle on reset" ON)
configure_bool_option(
    ENABLE_POWER_ON_RESET
    ENABLE_POWER_ON_RESET
    "Power cycle on reset: \t enabled"
    "Power cycle on reset: \t disabled"
)

option(ENABLE_OATH_APP "Enable/disable OATH application" ON)
configure_bool_option(
    ENABLE_OATH_APP
    ENABLE_OATH_APP
    "OATH Application: \t\t enabled"
    "OATH Application: \t\t disabled"
)

option(ENABLE_OTP_APP "Enable/disable OTP application" ON)
configure_bool_option(
    ENABLE_OTP_APP
    ENABLE_OTP_APP
    "OTP Application: \t\t enabled"
    "OTP Application: \t\t disabled"
)

option(DISABLE_PICO_VAULT "Disable Pico Vault support" OFF)
configure_bool_option(
    DISABLE_PICO_VAULT
    DISABLE_PICO_VAULT
    "Pico Vault: \t\t\t disabled"
    "Pico Vault: \t\t\t enabled"
)

if(FORBID_DISABLE_AUV)
    add_compile_definitions(FORBID_DISABLE_AUV=1)
endif()
if(DEFAULT_MCUV_NOT_REQUIRED)
    add_compile_definitions(DEFAULT_MCUV_NOT_REQUIRED=1)
endif()
if(DEFAULT_PIN_POLICY)
    add_compile_definitions(DEFAULT_PIN_POLICY=1)
endif()
if(MAX_PIN_RETRIES)
    add_compile_definitions(MAX_PIN_RETRIES=${MAX_PIN_RETRIES})
endif()
if(FORCE_BUTTON_WAIT)
    add_compile_definitions(FORCE_BUTTON_WAIT=1)
endif()

# Unified FIDO2 + OpenPGP + PIV + OATH + OTP always requires HID, CCID, WCID, and libcvc.
set(USB_ITF_HID 1)
set(USB_ITF_CCID 1)
set(USB_ITF_WCID 1)
set(ENABLE_LIBCVC 1)
include(pico-keys-sdk/picokeys_sdk_import.cmake)

if(ENABLE_PQC AND NOT ESP_PLATFORM)
    foreach(MLDSA_LEVEL 44 65 87)
        target_compile_definitions(mldsa${MLDSA_LEVEL} PRIVATE
            "MLD_CONFIG_FILE=\"${CMAKE_CURRENT_LIST_DIR}/src/fido2/mldsa_native_config.h\"")
    endforeach()
endif()

if(DISABLE_PICO_VAULT)
    set(PICO_VAULT_SDK_SOURCES
        "${CMAKE_CURRENT_LIST_DIR}/pico-keys-sdk/src/fs/vault_container.c"
        "${CMAKE_CURRENT_LIST_DIR}/pico-keys-sdk/src/vault.c"
    )
    list(REMOVE_ITEM PICOKEYS_SOURCES ${PICO_VAULT_SDK_SOURCES})
    if(TARGET picokeys_sdk)
        get_target_property(PICOKEYS_SDK_INTERFACE_SOURCES picokeys_sdk INTERFACE_SOURCES)
        list(REMOVE_ITEM PICOKEYS_SDK_INTERFACE_SOURCES ${PICO_VAULT_SDK_SOURCES})
        set_property(TARGET picokeys_sdk PROPERTY INTERFACE_SOURCES "${PICOKEYS_SDK_INTERFACE_SOURCES}")
    endif()
endif()

SET_BUILD_NUMBER("${CMAKE_CURRENT_LIST_DIR}")

if(NOT ESP_PLATFORM)
    set(SOURCES ${PICOKEYS_SOURCES})
endif()

list(APPEND SOURCES
    ${CMAKE_CURRENT_LIST_DIR}/src/fido2/files.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/fido.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/fido_mldsa.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/object_authorization.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/object_provider.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/resident_container.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/cmd_register.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/cmd_authenticate.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/cmd_version.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/cbor.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/cbor_reset.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/cbor_get_info.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/cbor_make_credential.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/event.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/known_apps.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/cbor_client_pin.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/credential.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/cbor_get_assertion.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/cbor_selection.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/cbor_cred_mgmt.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/cbor_config.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/cbor_vendor.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/cbor_large_blobs.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/management.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/defs.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-openpgp/src/openpgp/openpgp.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-openpgp/src/openpgp/object_provider.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-openpgp/src/openpgp/key_container.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-openpgp/src/openpgp/piv.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-openpgp/src/openpgp/cmd_select.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-openpgp/src/openpgp/cmd_get_data.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-openpgp/src/openpgp/cmd_verify.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-openpgp/src/openpgp/cmd_put_data.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-openpgp/src/openpgp/cmd_select_data.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-openpgp/src/openpgp/cmd_import_data.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-openpgp/src/openpgp/cmd_version.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-openpgp/src/openpgp/cmd_change_pin.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-openpgp/src/openpgp/cmd_mse.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-openpgp/src/openpgp/cmd_internal_aut.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-openpgp/src/openpgp/cmd_challenge.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-openpgp/src/openpgp/cmd_activate_file.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-openpgp/src/openpgp/cmd_terminate_df.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-openpgp/src/openpgp/cmd_pso.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-openpgp/src/openpgp/cmd_keypair_gen.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-openpgp/src/openpgp/cmd_reset_retry.c
    ${CMAKE_CURRENT_LIST_DIR}/pico-openpgp/src/openpgp/do.c
)

if(NOT DISABLE_PICO_VAULT)
    list(APPEND SOURCES
        ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/fido_vault.c
        ${CMAKE_CURRENT_LIST_DIR}/pico-openpgp/src/openpgp/openpgp_vault.c
    )
endif()

if(ENABLE_OATH_APP)
    list(APPEND SOURCES
        ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/oath_container.c
        ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/oath.c
    )
endif()

if(ENABLE_OTP_APP)
    list(APPEND SOURCES
        ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/otp_container.c
        ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/otp.c
    )
endif()

SET_VERSION(ver_major ver_minor "${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido/version.h")
if(ESP_PLATFORM)
    project(pico_fido2)
endif()

set(INCLUDES ${INCLUDES}
    ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src/fido
    ${CMAKE_CURRENT_LIST_DIR}/pico-fido/src
    ${CMAKE_CURRENT_LIST_DIR}/pico-openpgp/src/openpgp
    ${CMAKE_CURRENT_LIST_DIR}/pico-openpgp/src
)

if(NOT ESP_PLATFORM)
    target_sources(pico_fido2 PUBLIC ${SOURCES})
    target_include_directories(pico_fido2 PUBLIC ${INCLUDES})
    if(ENABLE_PQC)
        target_compile_definitions(pico_fido2 PRIVATE USB_BUFFER_SIZE=8192)
    endif()
    if(OPENPGP_TEST_INIT_LEGACY_PIN)
        target_compile_definitions(pico_fido2 PRIVATE OPENPGP_TEST_INIT_LEGACY_PIN=1)
    endif()
    if(ENABLE_ADMINLESS_MODE)
        target_compile_definitions(pico_fido2 PRIVATE ENABLE_ADMINLESS_MODE=1)
    endif()

    if(PICO_RP2350)
        if(NOT IS_CYW43)
            pico_set_binary_type(${CMAKE_PROJECT_NAME} default)
        endif()
    endif()

    set(COMMON_COMPILE_OPTIONS
        -Wall
    )
    target_compile_options(pico_fido2 PRIVATE ${COMMON_COMPILE_OPTIONS})

    picokeys_apply_strict_flags(
        SOURCES ${SOURCES}
        FILTER_REGEX "/src/fido2/|/pico-keys-sdk/src/|/pico-keys-sdk/config/"
    )

    if(NOT MSVC)
        string(FIND ${CMAKE_C_COMPILER} ":" COMPILER_COLON)
        if(${COMPILER_COLON} GREATER_EQUAL 0)
            target_compile_options(pico_fido2 PRIVATE
                -Wno-error=use-after-free
            )
        endif()
    endif()

    if(ENABLE_EMULATION)
        if(NOT MSVC)
            set(EMULATION_NON_MSVC_COMPILE_OPTIONS
                -fdata-sections
                -ffunction-sections
            )
            target_compile_options(pico_fido2 PRIVATE ${EMULATION_NON_MSVC_COMPILE_OPTIONS})
        endif()

        if(APPLE)
            set(EMULATION_APPLE_LINK_OPTIONS
                -Wl,-dead_strip
            )
            target_link_options(pico_fido2 PRIVATE ${EMULATION_APPLE_LINK_OPTIONS})

            if(DEBUG_APDU)
                set(DEBUG_APDU_SANITIZER_OPTIONS
                    -fsanitize=address
                    -g
                    -O1
                    -fno-omit-frame-pointer
                )
                target_compile_options(pico_fido2 PRIVATE ${DEBUG_APDU_SANITIZER_OPTIONS})
                target_link_options(pico_fido2 PRIVATE ${DEBUG_APDU_SANITIZER_OPTIONS})
            endif()
        elseif(MSVC)
            target_compile_options(pico_fido2 PUBLIC
                -WX
            )

            target_link_libraries(pico_fido2 PUBLIC wsock32 ws2_32 Bcrypt)
        else()
            set(EMULATION_NON_APPLE_LINK_OPTIONS
                -Wl,--gc-sections
            )
            target_link_options(pico_fido2 PRIVATE ${EMULATION_NON_APPLE_LINK_OPTIONS})
        endif()

        target_link_libraries(pico_fido2 PRIVATE picokeys_sdk mbedtls)
        if(NOT MSVC)
            target_link_libraries(pico_fido2 PRIVATE pthread m)
        endif()
    else()
        target_link_libraries(
            pico_fido2
            PRIVATE
                picokeys_sdk
                pico_stdlib
                pico_multicore
                hardware_flash
                hardware_sync
                hardware_adc
                pico_unique_id
                pico_aon_timer
                tinyusb_device
                tinyusb_board
        )
        pico_add_extra_outputs(${CMAKE_PROJECT_NAME})
    endif()
endif()
