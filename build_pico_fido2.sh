#!/usr/bin/env bash
#
# Workspace-relative RP2350 firmware builder for pico-fido2.
# Copyright (c) 2026 SirMonteiro.
# Licensed under GNU AGPL-3.0 (see LICENSE).

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PICO_SDK_DIR="${PICO_FIDO2_SDK_PATH:-${ROOT_DIR}/sdk/pico-sdk}"
PICOTOOL_DIR="${PICOTOOL_DIR:-${ROOT_DIR}/sdk/picotool-install/picotool}"
PICOTOOL_BIN="${PICOTOOL_DIR}/picotool"
BOARDS_DIR="${ROOT_DIR}/boards"
BUILD_ROOT="${ROOT_DIR}/build_release"
RELEASE_DIR="${ROOT_DIR}/release"
SECURE_BOOT_PKEY="${SECURE_BOOT_PKEY:-${ROOT_DIR}/keys/ec_private_key.pem}"
ENABLE_EDDSA="${ENABLE_EDDSA:-1}"
VIDPID="${VIDPID:-Yubikey5}"

if [[ ! -f "${PICO_SDK_DIR}/pico_sdk_init.cmake" ]]; then
    echo "ERROR: Workspace pico-sdk not found at ${PICO_SDK_DIR}. Run ./run_all.sh first." >&2
    exit 1
fi

if [[ ! -x "${PICOTOOL_BIN}" ]]; then
    echo "ERROR: Workspace picotool not found at ${PICOTOOL_BIN}. Run ./run_all.sh first." >&2
    exit 1
fi

if [[ ! -f "${SECURE_BOOT_PKEY}" ]]; then
    echo "ERROR: Secure Boot private key not found at ${SECURE_BOOT_PKEY}. Run ./keygen.sh first." >&2
    exit 1
fi

VERSION_HEADER="${ROOT_DIR}/pico-fido/src/fido/version.h"
if [[ -z "${VERSION_MAJOR:-}" || -z "${VERSION_MINOR:-}" ]]; then
    if [[ ! -f "${VERSION_HEADER}" ]]; then
        echo "ERROR: Version header not found at ${VERSION_HEADER}." >&2
        exit 1
    fi
    ver_hex="$(awk '/#define[[:space:]]+PICO_FIDO_VERSION[[:space:]]+0x/ {print $3; exit}' "${VERSION_HEADER}")"
    if [[ -z "${ver_hex}" ]]; then
        echo "ERROR: Could not parse PICO_FIDO_VERSION from ${VERSION_HEADER}." >&2
        exit 1
    fi
    ver_dec=$(( ver_hex ))
    VERSION_MAJOR="${VERSION_MAJOR:-$(( (ver_dec >> 8) & 0xff ))}"
    VERSION_MINOR="${VERSION_MINOR:-$(( ver_dec & 0xff ))}"
fi
SUFFIX="${VERSION_MAJOR}.${VERSION_MINOR}"

if [[ "$#" -gt 0 ]]; then
    boards=("$@")
elif [[ -n "${BOARDS:-}" ]]; then
    read -r -a boards <<< "${BOARDS}"
else
    boards=("pico2" "tenstar_usb")
fi

mkdir -p "${BUILD_ROOT}" "${RELEASE_DIR}"

export PICO_SDK_PATH="${PICO_SDK_DIR}"
export PICO_BOARD_HEADER_DIRS="${BOARDS_DIR}"

built_uf2s=()

for board in "${boards[@]}"; do
    board_build_dir="${BUILD_ROOT}/${board}"
    echo "==> Configuring and building pico-fido2 ${SUFFIX} for board '${board}'"
    mkdir -p "${board_build_dir}"

    cmake_args=(
        -S "${ROOT_DIR}"
        -B "${board_build_dir}"
        -DPICO_SDK_PATH="${PICO_SDK_DIR}"
        -Dpicotool_DIR="${PICOTOOL_DIR}"
        -DPICO_BOARD="${board}"
        -DPICO_BOARD_HEADER_DIRS="${BOARDS_DIR}"
        -DSECURE_BOOT_PKEY="${SECURE_BOOT_PKEY}"
        -DENABLE_EDDSA="${ENABLE_EDDSA}"
        -DVIDPID="${VIDPID}"
    )

    if [[ -n "${ENABLE_PQC:-}" ]]; then
        cmake_args+=(-DENABLE_PQC="${ENABLE_PQC}")
    fi

    cmake "${cmake_args[@]}"
    cmake --build "${board_build_dir}" -j"$(nproc)"

    out_uf2="${RELEASE_DIR}/pico_fido2_${board}-${SUFFIX}.uf2"
    cp "${board_build_dir}/pico_fido2.uf2" "${out_uf2}"
    built_uf2s+=("${out_uf2}")

    if [[ -f "${board_build_dir}/pico_fido2.otp.json" ]]; then
        cp "${board_build_dir}/pico_fido2.otp.json" "${RELEASE_DIR}/pico_fido2_${board}-${SUFFIX}.otp.json"
    fi

    echo "==> Verifying ${out_uf2} with workspace picotool"
    info_out="$("${PICOTOOL_BIN}" info -a "${out_uf2}")"
    echo "${info_out}" | grep -E "pico_board:|sdk version:|version:|rollback version:|hash:|signature:"
    if ! echo "${info_out}" | grep -q "pico_board:[[:space:]]*${board}$"; then
        echo "ERROR: Built UF2 pico_board does not match expected '${board}'." >&2
        exit 1
    fi
    if ! echo "${info_out}" | grep -q "signature:[[:space:]]*verified"; then
        echo "ERROR: Built UF2 signature did not verify." >&2
        exit 1
    fi
done

echo "==> Build complete. SHA-256 checksums:"
sha256sum "${built_uf2s[@]}"
