# Paxx-managed Obico package plan

## Decision

Proceed with versioned Obico package releases in this repository without
waiting for a Paxx firmware change. The existing SSH installer can install
and update those pinned releases, making the Obico payload reproducible. This
does not add a firmware UI entry or remove the SSH step.

Keep the SSH installer supported for current installs and recovery. Treat a
Paxx-managed install as a later optional integration; it would make normal
setup and lifecycle management available through the firmware UI, while the
SSH script remains useful for recovery and older firmware.

The current installer writes `obico_starter.py` into Moonraker's components
directory and adds `[obico_starter]` to the Extended Moonraker config. The
`restore` command repairs those files after a firmware update. A versioned
archive and checksum from this repository alone cannot make that firmware
integration happen: Paxx must pin the package and own its enable, startup,
shutdown, and removal lifecycle. The managed integration should also retire
the legacy Moonraker component safely so an obsolete `[obico_starter]` section
cannot remain unparsed.

## What can ship without Paxx

This repository can publish a tagged, immutable Obico source archive with a
matching SHA-256 file, pin the upstream Obico source revision, and update
`obico-install.sh` to consume and verify the downloaded release archive. The
installer still installs Python dependencies from the packaged
`requirements.txt` on the printer. That release work can proceed independently
and improves source repeatability. Users would still use the current SSH
bootstrap to install or repair it; the firmware would not discover the release
by itself.

## Automatic recovery without a Paxx change

Paxx's [data persistence docs](https://github.com/paxx12-snapmaker-u1/SnapmakerU1-Extended-Firmware/blob/develop/docs/data_persistence.md)
say firmware upgrades remove persisted system-level changes and `/oem/.debug`,
while `/home/lava/printer_data` persists. Its [custom include docs](https://github.com/paxx12-snapmaker-u1/SnapmakerU1-Extended-Firmware/blob/develop/docs/klipper_includes.md)
document persistent Klipper and Moonraker config includes. Klipper's
[`delayed_gcode`](https://www.klipper3d.org/Command_Templates.html#delayed-gcodes)
can run after Klipper becomes ready, but a macro needs a shell command bridge
to execute `/userdata/obico-install.sh restore`. The current Paxx
documentation and source do not establish that such a bridge is bundled and
survives firmware upgrades.

Before adding an automatic restore macro, verify that the target firmware has
a persistent shell command bridge after an upgrade. If it does, the Obico
installer can add an idempotent macro that checks for the missing component,
runs `restore` only when needed, and lets the script restart Moonraker. If it
does not, an Obico-only change cannot launch the repair script at boot; the
current SSH restore remains necessary after an upgrade. A macro by itself
cannot provide the missing shell execution path.

## Stages

### 1. Build a standalone release now

Build a reproducible source archive from an exact upstream Obico release tag.
Do not build release assets from a moving `master` reference. Dependency
resolution remains part of installation from the packaged `requirements.txt`;
the source archive does not bundle a Python wheelhouse.

- Publish an immutable, versioned `.tar.gz` or `.zip` asset with a matching
  SHA-256 file and source/build metadata.
- Update the SSH installer to fetch and verify this release while preserving
  the existing config and recovery behavior.
- Add CI checks for archive structure, version metadata, and checksum
  generation before enabling tag-based publication. Gate publication on
  review and printer validation.

### 2. Check the automatic repair hook

Verify on the printer whether a supported shell command bridge is available
and still present after firmware upgrade. If not, document SSH `restore` as
the required repair step and avoid shipping a macro that cannot execute it.

### 3. Add Paxx package support if adopted later

Paxx's current `extended-pkg` design uses a version-pinned archive URL and
SHA-256 digest. A later firmware change would still need a package definition
and Firmware Config lifecycle hooks. Before that work, agree on:

- Package name, version format, archive layout, and install directory.
- Runtime account and how the firmware starts and stops Obico.
- Persistent config, logs, and state locations.
- How dependencies are installed on the printer.
- How existing SSH installs migrate without losing their Obico link or
  camera settings.
- How disable and removal stop Obico and clean only managed files.

The firmware package definition and Firmware Config action belong in the
Paxx repository. A release asset from this repository alone does not complete
that integration.

### 4. Integrate and migrate in Paxx

Paxx can then add a package definition pinned to the tested release URL and
SHA-256, plus the firmware configuration and lifecycle hooks. The integration
should download only when enabled, start one Obico process, preserve user
configuration across upgrades, and stop cleanly when disabled.

Migration should be explicit and idempotent. It should back up the current
Obico config, stop the SSH-managed process, and remove the legacy Moonraker
include and component only after confirming they are the Obico files created
by this installer. It must not remove unrelated Moonraker components or user
configuration.

### 5. Validate before changing the recommended install path

On a U1 with Paxx Extended Firmware, verify:

1. A clean managed install links to the selected Obico server and starts once.
2. Upgrading the package preserves the link, camera configuration, and logs.
3. Disabling and re-enabling the integration stops and starts the same
   managed installation without duplicate processes.
4. A firmware upgrade leaves Obico working and produces no failed-plugin or
   unparsed `[obico_starter]` warning.
5. An existing SSH installation migrates without requiring the user to link
   the printer again.
6. The SSH `backup`, `doctor`, and `restore` commands remain usable for
   recovery on supported firmware versions.

Only after those checks pass should the user-facing setup instructions
recommend Paxx-managed installation first. Keep the SSH installer documented
as the recovery route.

## Scope

This plan prepares the Obico repository to supply a pinned package and a safe
migration path. It does not change Paxx firmware, Moonraker, or Fluidd. A
complete automatic install and firmware-update recovery path depends on the
separate Paxx integration being accepted and released.
