# Contributing

This project is released solely under the GNU Affero General Public License v3.0 (AGPL-3.0). See [LICENSE](LICENSE) for full terms.

> [!NOTE]
> Version 8.4 is the final planned release of this repository. Active hardware key setups have moved to [RS-Key](https://github.com/RS-Key/RS-Key). Bug reports and forks under AGPL-3.0 remain welcome.

## Licensing terms

By opening a pull request, you confirm that:

1. You have the right to contribute the code under the GNU AGPL-3.0 license.
2. Your changes will be distributed under the GNU AGPL-3.0 license alongside existing copyright notices.
3. Any modified upstream file carries a brief dated modification notice per AGPL-3.0 section 5(a).

## Submitting changes

1. Keep changes focused and explain the problem and hardware or board tested (`tenstar_usb` or `pico2`).
2. Never commit private keys (`*.pem`, `*.key`) or build outputs (`sdk/`, `build_release/`, `release/`).
3. Follow Conventional Commits for commit messages (`feat:`, `fix:`, `refactor:`, `docs:`, `ci:`, `chore:`).
4. Verify local builds with `./run_all.sh` and `./build_pico_fido2.sh` before opening a pull request.
