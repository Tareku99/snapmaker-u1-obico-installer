# Snapmaker U1 Obico installer

- Start with `obico-install.sh` for command handling and recovery. Trace packaged files through `package/` and `scripts/build-obico-package.sh`. For Janus changes check `scripts/build-u1-janus.sh` and `THIRD_PARTY_NOTICES.md`.
- Preserve user configuration, credentials and backups across updates and restores. When changing recovery, cover both missing files and an already restored installation. Check that repeating the operation preserves user data.
- Run `bash -n obico-install.sh` for syntax and `bash tests/installer.sh` from the repository root on Linux for the installer suite. Add regression cases to the temporary test environment before using a printer.
- Report local tests, package builds and printer checks separately. A successful restore alone does not establish persistence across a reboot or firmware upgrade. Redact device tokens and pairing details.
