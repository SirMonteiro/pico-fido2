#!/usr/bin/env bash
#
# Workspace bootstrap, keypair check, and idempotent patch runner for pico-fido2.
# Copyright (c) 2026 SirMonteiro.
# Licensed under GNU AGPL-3.0 (see LICENSE).

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PICO_SDK_DIR="${PICO_FIDO2_SDK_PATH:-${ROOT_DIR}/sdk/pico-sdk}"
PICO_SDK_TAG="${PICO_SDK_TAG:-2.3.1}"
PICO_SDK_REPO="${PICO_SDK_REPO:-https://github.com/raspberrypi/pico-sdk.git}"
PICOTOOL_TAG="${PICOTOOL_TAG:-2.3.1}"
PICOTOOL_REPO="${PICOTOOL_REPO:-https://github.com/raspberrypi/picotool.git}"
PICOTOOL_SRC_DIR="${ROOT_DIR}/sdk/picotool-src"
PICOTOOL_BUILD_DIR="${ROOT_DIR}/sdk/picotool-build"
PICOTOOL_INSTALL_DIR="${ROOT_DIR}/sdk/picotool-install"

echo "==> Initializing git submodules"
git -C "${ROOT_DIR}" submodule update --init --recursive

echo "==> Ensuring workspace-local pico-sdk (${PICO_SDK_TAG}) at ${PICO_SDK_DIR}"
if [[ ! -f "${PICO_SDK_DIR}/pico_sdk_init.cmake" ]]; then
    mkdir -p "$(dirname "${PICO_SDK_DIR}")"
    git clone --branch "${PICO_SDK_TAG}" --depth 1 "${PICO_SDK_REPO}" "${PICO_SDK_DIR}"
    git -C "${PICO_SDK_DIR}" submodule update --init --depth 1
else
    echo "Workspace pico-sdk already present at ${PICO_SDK_DIR}"
fi

echo "==> Ensuring workspace-local picotool (${PICOTOOL_TAG}) at ${PICOTOOL_INSTALL_DIR}"
if [[ ! -x "${PICOTOOL_INSTALL_DIR}/picotool/picotool" ]]; then
    if [[ ! -f "${PICOTOOL_SRC_DIR}/CMakeLists.txt" ]]; then
        mkdir -p "$(dirname "${PICOTOOL_SRC_DIR}")"
        git clone --branch "${PICOTOOL_TAG}" --depth 1 "${PICOTOOL_REPO}" "${PICOTOOL_SRC_DIR}"
    fi
    cmake -S "${PICOTOOL_SRC_DIR}" -B "${PICOTOOL_BUILD_DIR}" \
        -DPICO_SDK_PATH="${PICO_SDK_DIR}" \
        -DCMAKE_INSTALL_PREFIX="${PICOTOOL_INSTALL_DIR}" \
        -DPICOTOOL_FLAT_INSTALL=1
    cmake --build "${PICOTOOL_BUILD_DIR}" -j"$(nproc)"
    cmake --install "${PICOTOOL_BUILD_DIR}"
else
    echo "Workspace picotool already present: $("${PICOTOOL_INSTALL_DIR}/picotool/picotool" version)"
fi

if [[ "${SKIP_KEYGEN:-0}" != "1" ]]; then
    echo "==> Checking Secure Boot keypair"
    "${ROOT_DIR}/keygen.sh"
fi

echo "==> Applying patches idempotently"
shopt -s nullglob
for patch_file in "${ROOT_DIR}"/patches/*.patch; do
    patch_name="$(basename "${patch_file}")"
    if patch -d "${ROOT_DIR}" -Np0 --dry-run --silent < "${patch_file}" >/dev/null 2>&1; then
        echo "Applying ${patch_name}"
        patch -d "${ROOT_DIR}" -Np0 < "${patch_file}"
    elif patch -d "${ROOT_DIR}" -Np0 -R --dry-run --silent < "${patch_file}" >/dev/null 2>&1; then
        echo "Already applied: ${patch_name} (skipping)"
    else
        echo "ERROR: Patch ${patch_name} does not apply cleanly and is not already applied." >&2
        patch -d "${ROOT_DIR}" -Np0 --dry-run < "${patch_file}" || true
        exit 1
    fi
done

echo "==> Workspace setup complete"
