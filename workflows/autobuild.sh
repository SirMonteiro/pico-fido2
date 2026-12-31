#!/usr/bin/env bash
#
# CI helper wrapper for pico-fido2 (workspace-relative RP2350 and emulation builds).
# Copyright (c) 2026 SirMonteiro.
# Licensed under GNU AGPL-3.0 (see LICENSE).

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MODE="${1:-pico}"

case "${MODE}" in
    pico)
        "${ROOT_DIR}/run_all.sh"
        "${ROOT_DIR}/build_pico_fido2.sh" pico2 tenstar_usb
        ;;
    local)
        SKIP_KEYGEN=1 "${ROOT_DIR}/run_all.sh"
        cmake -S "${ROOT_DIR}" -B "${ROOT_DIR}/build" -DENABLE_EMULATION=1
        cmake --build "${ROOT_DIR}/build" -j"$(nproc)"
        ;;
    *)
        echo "Usage: $0 [pico|local]" >&2
        exit 1
        ;;
esac
