# Secure Boot signing keys

This directory stores the secp256k1 keypair used to sign RP2350 Secure Boot firmware images:

- `ec_private_key.pem` (mode `0600`, gitignored)
- `ec_public_key.pem` (mode `0644`, gitignored)

## Rules

1. Never commit `ec_private_key.pem` to git.
2. Back up both files offline before loading `*.otp.json` onto an RP2350. Once OTP Secure Boot is locked, the chip only boots firmware signed by this keypair.
3. Run `./keygen.sh` to create a keypair if none exists. The script verifies existing pairs and refuses to overwrite or replace an existing or partial keypair.
