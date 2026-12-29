#!/usr/bin/env bash
#
# Secure Boot secp256k1 keypair generator for pico-fido2.
# Copyright (c) 2026 SirMonteiro.
# Licensed under GNU AGPL-3.0 (see LICENSE).
#
# Guarantees:
# - Never overwrites an existing private or public key.
# - Fails closed on partial or mismatched keypairs.
# - Refuses to generate a duplicate keypair if legacy keys exist in repo root.

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KEYS_DIR="${KEYS_DIR:-${ROOT_DIR}/keys}"
PRIVATE_KEY="${KEYS_DIR}/ec_private_key.pem"
PUBLIC_KEY="${KEYS_DIR}/ec_public_key.pem"
LEGACY_PRIVATE_KEY="${ROOT_DIR}/ec_private_key.pem"
LEGACY_PUBLIC_KEY="${ROOT_DIR}/ec_public_key.pem"

print_fingerprint() {
    local pub_file="$1"
    local fp
    fp="$(openssl pkey -pubin -in "${pub_file}" -outform DER 2>/dev/null | openssl dgst -sha256 | awk '{print $NF}')"
    echo "Public key SHA-256 fingerprint: ${fp}"
}

verify_keypair_match() {
    local priv_file="$1"
    local pub_file="$2"
    local derived_pub existing_pub
    derived_pub="$(openssl pkey -in "${priv_file}" -pubout -outform DER 2>/dev/null | openssl dgst -sha256 | awk '{print $NF}')"
    existing_pub="$(openssl pkey -pubin -in "${pub_file}" -outform DER 2>/dev/null | openssl dgst -sha256 | awk '{print $NF}')"
    if [[ "${derived_pub}" != "${existing_pub}" ]]; then
        echo "ERROR: ${PRIVATE_KEY} and ${PUBLIC_KEY} do not match. Refusing to modify keys." >&2
        exit 1
    fi
}

mkdir -p "${KEYS_DIR}"
chmod 700 "${KEYS_DIR}"

if [[ -e "${PRIVATE_KEY}" && -e "${PUBLIC_KEY}" ]]; then
    chmod 600 "${PRIVATE_KEY}"
    chmod 644 "${PUBLIC_KEY}"
    verify_keypair_match "${PRIVATE_KEY}" "${PUBLIC_KEY}"
    echo "Existing Secure Boot keypair verified in ${KEYS_DIR}. Not overwriting."
    print_fingerprint "${PUBLIC_KEY}"
    exit 0
fi

if [[ -e "${PRIVATE_KEY}" || -e "${PUBLIC_KEY}" ]]; then
    echo "ERROR: Incomplete keypair detected in ${KEYS_DIR}." >&2
    echo "Only one of ec_private_key.pem or ec_public_key.pem exists." >&2
    echo "Refusing to overwrite. Restore the missing file or move it aside manually." >&2
    exit 1
fi

if [[ -e "${LEGACY_PRIVATE_KEY}" || -e "${LEGACY_PUBLIC_KEY}" ]]; then
    echo "ERROR: Legacy key file(s) found in repository root (${ROOT_DIR})." >&2
    echo "Refusing to generate a new keypair so existing Secure Boot keys are not split." >&2
    echo "Move your existing key(s) into ${KEYS_DIR}/ and re-run ./keygen.sh:" >&2
    echo "  mv -n \"${LEGACY_PRIVATE_KEY}\" \"${LEGACY_PUBLIC_KEY}\" \"${KEYS_DIR}/\"" >&2
    exit 1
fi

umask 077
tmp_priv="$(mktemp "${KEYS_DIR}/.ec_private_key.XXXXXX")"
tmp_pub="$(mktemp "${KEYS_DIR}/.ec_public_key.XXXXXX")"
cleanup() {
    rm -f "${tmp_priv}" "${tmp_pub}"
}
trap cleanup EXIT

openssl ecparam -genkey -name secp256k1 -noout -out "${tmp_priv}"
openssl pkey -in "${tmp_priv}" -pubout -out "${tmp_pub}" 2>/dev/null
verify_keypair_match "${tmp_priv}" "${tmp_pub}"

chmod 600 "${tmp_priv}"
chmod 644 "${tmp_pub}"
mv -n "${tmp_priv}" "${PRIVATE_KEY}"
mv -n "${tmp_pub}" "${PUBLIC_KEY}"
trap - EXIT

if [[ ! -s "${PRIVATE_KEY}" || ! -s "${PUBLIC_KEY}" ]]; then
    echo "ERROR: Failed to place generated keys into ${KEYS_DIR}." >&2
    exit 1
fi

echo "Generated new Secure Boot secp256k1 keypair in ${KEYS_DIR}."
print_fingerprint "${PUBLIC_KEY}"
echo "IMPORTANT: Back up ${PRIVATE_KEY} and ${PUBLIC_KEY} offline before enabling OTP Secure Boot."
