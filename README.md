> [!IMPORTANT]
> **Version 8.4 is the final release of this repository.**
>
> My hardware security keys are now based on [RS-Key](https://github.com/RS-Key/RS-Key), a Rust firmware for RP2350 boards. This repository stays public under GNU AGPL-3.0 for anyone still building or maintaining RP2350 boards running Pico FIDO2 7.6 or 8.4.

# Pico FIDO2 for RP2350

This fork compiles a single RP2350 firmware image combining [Pico FIDO](https://github.com/polhenarejos/pico-fido) (`v8.4`), [Pico OpenPGP](https://github.com/polhenarejos/pico-openpgp) (`v5.0`), and [Pico Keys SDK](https://github.com/polhenarejos/pico-keys-sdk) (`9d7d77b`). It turns an RP2350 board such as the Tenstar RP2350 USB or Raspberry Pi Pico 2 into a YubiKey 5 compatible USB security key with FIDO2, FIDO U2F, OpenPGP v3.4, PIV, OATH, and Yubico OTP support.

The fork starts from upstream `pico-fido2` commit `d70c20c6` before upstream rewrote its commit history and moved its configurator behind a commercial model. All patches, board definitions, and build scripts live in this repository so you can compile and sign your own RP2350 Secure Boot images locally or in GitHub Actions.

## Changes from original Pico FIDO and Pico FIDO2

- **Unified v8.4 and OpenPGP v5.0 firmware.** Combines `pico-fido` v8.4 (with Post-Quantum Cryptography ML-DSA 44/65/87, ML-KEM, EdDSA, and Pico Vault) and `pico-openpgp` v5.0 (OpenPGP v3.4, PIV, `libcvc`, and Gnuk admin-less mode) into one RP2350 binary.
- **Firmware-enforced PIN complexity.** Adapted from [Token2's pico-fido fork](https://github.com/token2/pico-fido) so weak PINs are rejected on the microcontroller regardless of client software. Numeric PINs require at least 6 digits. Alphanumeric PINs require at least 8 characters across at least 2 character categories (digits, uppercase, lowercase, or symbols). Sequential, repeated, palindromic, and triple-repeated patterns are rejected. This repo modifies Token2's to a harden model to solve the same [Security Advisory](https://www.token2.com/img/T2-SA-RP2350-Dec2025.pdf). Example on how this helps final users can be viewed in [Token2's pin complexity in action chart](https://www.token2.com/pages/token2-fido2-pin-see-the-pin-complexity-in-action).
- **Higher default minimum PIN length.** Raises the default `minPINLength` advertised by `authenticatorGetInfo` and enforced by `authenticatorConfig` from `4` to `8`.
- **YubiKey 5 USB and protocol identity.** Builds with `-DVIDPID=Yubikey5` (`0x1050:0x0407`), sets the FIDO2 AAGUID to `ee882879-721c-4913-9775-3dfcce97072a` (YubiKey 5 USB-A, No NFC), sets the OpenPGP AID manufacturer bytes to `0x00 0x06` (Yubico), and patches USB string descriptors to `Yubico` / `YubiKey` / `OTP+FIDO+CCID Interface` with WebUSB landing disabled (URL set to `pico.gabrielsouza.top`). This allows management with `ykman` and Yubico Authenticator alongside `fido2-manage` and `picoforge`.
- **Workspace-relative SDK and board support.** Bootstraps Raspberry Pi Pico SDK `2.3.1` and `picotool` `2.3.1` inside `sdk/` without modifying system paths. Adds `boards/tenstar_usb.h` (Tenstar RP2350 USB, WS2812 RGB LED on GPIO 22, 16 MiB flash) using `PICO_BOARD_HEADER_DIRS`.
- **Safe Secure Boot keypair handling.** Stores the secp256k1 Secure Boot keypair in `keys/` (`0700` directory, `0600` private key, gitignored). `keygen.sh` verifies existing pairs by SHA-256 fingerprint and refuses to overwrite existing, partial, or legacy root key files.

See [patches/](patches/) for the exact diffs applied on top of the three upstream submodules.

## Prerequisites

Install the ARM Cortex-M toolchain, CMake, OpenSSL, and libusb development headers.

On Arch Linux:

```sh
sudo pacman -Sy --needed base-devel cmake git openssl patch python3 arm-none-eabi-gcc arm-none-eabi-newlib libusb pkgconf
```

On Ubuntu or Debian:

```sh
sudo apt-get update
sudo apt-get install -y build-essential cmake git openssl patch python3 gcc-arm-none-eabi libnewlib-arm-none-eabi libstdc++-arm-none-eabi-newlib libusb-1.0-0-dev pkg-config
```

## Build locally

1. Clone this repository and run the workspace setup script:

```sh
git clone https://github.com/SirMonteiro/pico-fido2.git
cd pico-fido2
./run_all.sh
```

`run_all.sh` initializes the git submodules, clones Pico SDK `2.3.1` into `sdk/pico-sdk`, builds matching `picotool` `2.3.1` into `sdk/picotool-install`, creates or verifies the Secure Boot keypair in `keys/`, and applies every patch in `patches/` idempotently.

2. Compile and verify the firmware images for both `pico2` and `tenstar_usb`:

```sh
./build_pico_fido2.sh
```

To build a single board, pass the board name as an argument:

```sh
./build_pico_fido2.sh tenstar_usb
```

Compiled files land in `release/`:

- `release/pico_fido2_tenstar_usb-8.4.uf2`
- `release/pico_fido2_pico2-8.4.uf2`
- Matching `.otp.json` files for RP2350 Secure Boot OTP provisioning

`build_pico_fido2.sh` verifies every `.uf2` with workspace `picotool info -a` to confirm the board target, hash, and signature, then prints SHA-256 checksums.

## Flash and harden an RP2350

1. Hold the **BOOTSEL** button while plugging the board into USB.
2. Copy the `.uf2` matching your board onto the mounted `RP2350` mass-storage drive. The board unmounts and reboots into the firmware.
3. Back up `keys/ec_private_key.pem` and `keys/ec_public_key.pem` offline before enabling Secure Boot. Once OTP Secure Boot is locked, the RP2350 rejects any firmware signed with another key.
4. Optional permanent RP2350 hardening (run only after verifying your key backup and testing the flashed firmware):

```sh
# Lock Secure Boot to your signing key (permanent)
./sdk/picotool-install/picotool/picotool otp load release/pico_fido2_tenstar_usb-8.4.otp.json

# Disable debug ports, invalidate unused boot key slots, and enable glitch detector (permanent)
./sdk/picotool-install/picotool/picotool otp set OTP_DATA_CRIT1.DEBUG_DISABLE 1
./sdk/picotool-install/picotool/picotool otp set OTP_DATA_BOOT_FLAGS1.KEY_INVALID 0xe
./sdk/picotool-install/picotool/picotool otp set OTP_DATA_CRIT1.GLITCH_DETECTOR_ENABLE 1
./sdk/picotool-install/picotool/picotool otp set OTP_DATA_CRIT1.GLITCH_DETECTOR_SENS 3
```

## GitHub Actions setup for signed builds

The workflow in [.github/workflows/build-release.yml](.github/workflows/build-release.yml) builds both `pico2` and `tenstar_usb`, verifies each UF2 with `picotool`, removes the private key in an `always()` cleanup step, and publishes only `.uf2` files to GitHub Releases.

To sign builds with your own Secure Boot private key in GitHub Actions:

1. Encode your local private key as single-line Base64 without line wraps:

```sh
# Linux
base64 -w 0 keys/ec_private_key.pem

# macOS
base64 -i keys/ec_private_key.pem | tr -d '\n'
```

2. Open your fork on GitHub and go to **Settings > Secrets and variables > Actions**.
3. Select **New repository secret**.
4. Set **Name** to `SECURE_BOOT_PRIVATE_KEY_B64`.
5. Paste the single-line Base64 output into **Secret** and select **Add secret**.
6. Trigger a signed release in either way:
   - Push a version tag such as `git tag v8.4 && git push origin v8.4`.
   - Open **Actions > Build and Release RP2350 > Run workflow**, and optionally enter a `release_tag` (for example `v8.4`) to upload the `.uf2` files to that release.

Pull requests and manual runs without `SECURE_BOOT_PRIVATE_KEY_B64` use an ephemeral throwaway keypair for compile verification only and refuse to publish a release.

## License and credits

This repository is licensed under the GNU Affero General Public License v3.0 (AGPL-3.0). See [LICENSE](LICENSE) for full terms.

- Upstream firmware and SDK by Pol Henarejos: [pico-fido](https://github.com/polhenarejos/pico-fido), [pico-openpgp](https://github.com/polhenarejos/pico-openpgp), and [pico-keys-sdk](https://github.com/polhenarejos/pico-keys-sdk) (AGPL-3.0).
- PIN complexity enforcement derived from [Token2's pico-fido fork](https://github.com/token2/pico-fido) (Copyright 2025 Token2 Sàrl).
- Board header [boards/tenstar_usb.h](boards/tenstar_usb.h) adapted from Raspberry Pi Pico SDK `pico2.h` (BSD-3-Clause).
- Note on USB VID/PID: this repository contains source patches so you can compile personal YubiKey 5 compatible firmware. Do not redistribute binaries commercially with a USB VID/PID you do not own.
