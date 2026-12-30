# Snapmaker U1 Obico Installer

This installer runs Moonraker-Obico on a Snapmaker U1 with Paxx Extended Firmware. You can link the printer to Obico Cloud or to your own Obico server for remote monitoring and print failure detection.

## Install and link your printer

You need [Paxx Extended Firmware](https://github.com/paxx12-snapmaker-u1/SnapmakerU1-Extended-Firmware), root access over SSH, an internet connection from the printer to download the client and its Python dependencies, and an Obico account.

**1. Download the installer.** Open an SSH session to the printer as root. Use the same session for the commands below.

```bash
curl -fsSLo /tmp/obico-install.sh \
  https://github.com/Tareku99/snapmaker-u1-obico-installer/releases/latest/download/obico-install.sh
```

**2. Run it and choose your server.**

```bash
bash /tmp/obico-install.sh install
```

- Choose **Obico Cloud** to use [app.obico.io](https://app.obico.io).
- Choose **Self-Hosted Obico** if you already have a server. Enter its full address as seen by the printer, including the port if needed, such as `http://192.168.1.100:3334`. For server setup, see the [Obico Docker guide](https://www.obico.io/docs/server-guides/install/), the [Obico Unraid guide](https://www.obico.io/docs/server-guides/platform-specific/unraid_guide/), or the [community Unraid container](https://github.com/imagegenius/docker-obico).

**3. Follow the linking prompts.** The installer restarts Moonraker, which launches Obico shortly after Klippy is ready. Check that the printer appears online in Obico.

If you want to link later, add `--no-link` to the install command. When you are ready to link, run:

```bash
cd /userdata/moonraker-src
/userdata/obico-venv/bin/python -m moonraker_obico.link -c moonraker-obico.cfg
```

After linking, run `bash /tmp/obico-install.sh restore` to restart Moonraker and reload the config. If you manage the Obico process yourself, use `install --no-autostart` and restart that process after linking.

## Update an existing installation

Download a fresh copy of the installer with the command above, then run:

```bash
bash /tmp/obico-install.sh update
```

`update` keeps your server settings, printer link, and existing autostart settings. The installer downloads the replacement before stopping Obico. It attempts to restore the previous installation if dependency installation or the Moonraker restart check fails. If Moonraker comes up but Obico has yet to start, the installer prints a warning and keeps the update. Check the logs and the printer's status in Obico.

Both commands download and verify the combined package matching the installer.
Use a fresh installer for each upgrade. Advanced users can request an upstream
source tag explicitly with `bash /tmp/obico-install.sh update v2.2.8`.

To check versions before updating, run

```bash
/userdata/obico-install.sh version
```

You can also run `bash /tmp/obico-install.sh version` with a freshly downloaded
installer. The output shows the version of the script you ran, the installed
Obico version, and the package and installer versions when recorded. New
installs and updates also record the upstream commit when available. Older
installations may only show the Obico ref. Updates show the installed version
and requested package or ref before downloading, then the selected version
before changing the installation.

## Install or update from a versioned package

Each [Snapmaker U1 Obico release](https://github.com/Tareku99/snapmaker-u1-obico-installer/releases)
includes Obico and optional Janus in one archive. Normally you only download
`obico-install.sh`. To transfer the package manually, also copy `obico-u1.tar.gz`
and its `.sha256` file to `/tmp` on the printer. The separate
`obico-u1-sources.tar.gz` contains [third-party sources and notices](THIRD_PARTY_NOTICES.md).

```bash
bash /tmp/obico-install.sh install --obico-bundle /tmp/obico-u1.tar.gz
```

For an existing installation, use `update` in place of `install`. The
installer verifies the archive using its adjacent `.sha256` file and reads
the Obico client version from the package manifest. You can pass
`--obico-bundle-sha256 HASH` when you want to provide the expected digest
directly. Package installation still uses SSH and installs Python dependencies
on the printer.

## Native live video preview

Native video sends the U1's H.264 camera feed through Janus on the printer. It
requires an ARM64 U1 running Paxx Extended Firmware with the
`/webcam/stream.h264` endpoint and a self-hosted Obico server. Run the installer
from `/tmp` with the printer idle because it restarts Moonraker.

Enable native video with
`update --native-video` for an already-linked printer or
`install --native-video` for a fresh setup.

```bash
cd /tmp
bash /tmp/obico-install.sh update --native-video
```

The installer verifies the exact release archive against its pinned SHA-256 and
stores Janus and its private libraries under `/userdata/obico-janus/runtime`.
Later updates reuse the verified copy and keep the linked config. Native video
uses this runtime and its own PID files. Uninstall removes the managed runtime
and leaves any other Janus installation in place.

For a draft, copy the installer, combined archive and checksum to the printer and run:

```bash
bash /tmp/obico-install.sh update --native-video --obico-bundle /tmp/obico-u1.tar.gz
```

The local archive must match the same pinned checksum as the download. An
earlier preview installation is migrated with the update command above.

## Back up, repair, or remove Obico

| What you want to do | Command |
| --- | --- |
| Show the installer and installed Obico versions | `/userdata/obico-install.sh version` |
| Copy the config, version information, and logs to `/userdata/obico-backup` | `bash /tmp/obico-install.sh backup` |
| Check Moonraker, Obico, disk space, and the local camera snapshot endpoint | `bash /tmp/obico-install.sh doctor` |
| Repair persistence and permissions after a firmware update | `/userdata/obico-install.sh restore` |
| Remove Obico and its logs, then restart Moonraker | `bash /tmp/obico-install.sh uninstall` |
| Remove Obico but keep the logs and a copy of the config | `bash /tmp/obico-install.sh uninstall --keep-config` |

`uninstall --keep-config` saves the config to `/userdata/obico-backup/moonraker-obico.cfg`. The backup can contain your Obico access token.

Add `--dry-run` to preview a change without making it, `--debug` to show extra download and staging details for install or update, or `--help` to see all options.

### If Obico stops starting after a firmware update

If Fluidd or Mainsail lists `obico_starter` as a failed plugin and warns about
an unparsed `[obico_starter]` section, the firmware update may have removed the
Obico autostart component while leaving its Moonraker config entry in place.
Firmware updates can clear system changes, so run `restore` if this happens.
[Paxx data persistence](https://github.com/paxx12-snapmaker-u1/SnapmakerU1-Extended-Firmware/blob/develop/docs/data_persistence.md)

Wait until the printer is idle, then SSH into it as root and run the saved
installer.

```bash
/userdata/obico-install.sh restore
```

The installer saves a copy in `/userdata` after a successful `install`,
`update`, or `restore`. If you have an older installation without that copy,
download the installer using the command under
[Install and link your printer](#install-and-link-your-printer) and run
`bash /tmp/obico-install.sh restore` once. For a preview installation, download
the installer from the same preview branch.

`restore` keeps your existing Obico link and camera settings. It recreates the
missing component when its Moonraker config entry is still present and restarts
Moonraker. Refresh Fluidd or Mainsail, then check that the printer is online in
Obico and that live video loads.

If the warning persists, run the same installer with `doctor` and check
`moonraker.log` for the traceback mentioning `obico_starter`. If the Obico
config or Python environment is missing, or the Moonraker config entry is gone
and you relied on autostart, run the installer with `backup` to save any
remaining Obico configuration before reinstalling and linking again.

## Troubleshooting

- **Obico is offline.** Confirm Klippy is ready, run `doctor`, and check the log with `tail -n 50 /userdata/obico-logs/moonraker-obico.log`.
- **The camera stopped working.** The generated Obico config uses the printer's IP address at install time, with `/webcam/stream.mjpg` for MJPEG and `/webcam/snapshot.jpg` for snapshots. If the printer's IP changed, check the URLs in the Obico config. `doctor` checks the local snapshot endpoint.
- **You need help.** Include the Paxx firmware version, the command you ran, and relevant installer or log output. Remove any credentials or tokens before sharing. [Report an issue](https://github.com/Tareku99/snapmaker-u1-obico-installer/issues)

### Files on the printer

| File or directory | Purpose |
| --- | --- |
| `/userdata/moonraker-src/moonraker-obico.cfg` | Obico server, link credentials, Moonraker connection, and camera settings |
| `/userdata/obico-logs/moonraker-obico.log` | Obico client log |
| `/userdata/obico-venv/` | Python environment for Obico |
| `/userdata/obico-version.cfg` | Installed client ref and installer version |
| `/userdata/obico-backup/` | Files saved by `backup` or `uninstall --keep-config` |
| `/userdata/obico-install.sh` | Local installer copy for recovery after firmware updates |
| `/home/lava/printer_data/config/extended/moonraker/05_obico.cfg` | Moonraker config entry that enables Obico autostart |
| `/home/lava/moonraker/moonraker/components/obico_starter.py` | Moonraker component that starts the Obico process |

## Development

Run `bash tests/installer.sh` from the repository on Linux. GitHub Actions runs the same tests with simulated printer services and temporary files.

The [release guide](docs/obico-package-release.md) covers the single workflow
for the installer, Obico and Janus, including [native video validation](docs/janus-release.md).

Thanks to [Obico](https://github.com/TheSpaghettiDetective/moonraker-obico), [Paxx Extended Firmware](https://github.com/paxx12-snapmaker-u1/SnapmakerU1-Extended-Firmware), and [D3LZ](https://github.com/D3LZ-D3LZ-D3LZ/u1obico).

[Changelog](CHANGELOG.md) · [MIT License](LICENSE.md)
