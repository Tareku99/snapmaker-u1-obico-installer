# Paxx-managed Obico package plan

## Decision

Keep the SSH installer supported for current installs and recovery. Make a
Paxx-managed package the target for normal installation, updates, and removal
once the firmware integration is available and validated on a printer. Keep
the SSH script as a recovery and compatibility path after that transition.

The current installer writes `obico_starter.py` into Moonraker's components
directory and adds `[obico_starter]` to the Extended Moonraker config. The
`restore` command repairs those files after a firmware update. A versioned
archive and checksum from this repository alone cannot make that firmware
integration happen: Paxx must pin the package and own its enable, startup,
shutdown, and removal lifecycle. The managed integration should also retire
the legacy Moonraker component safely so an obsolete `[obico_starter]` section
cannot remain unparsed.

## Stages

### 1. Agree on the package boundary

Before building a public managed package, agree with Paxx maintainers on:

- The package name, version format, archive layout, and install directory.
- Which account runs Obico and how the firmware starts and stops it.
- Where the linked Obico config, logs, and other persistent state live across
  package upgrades and firmware updates.
- How Obico Python dependencies are pinned and installed on the printer.
- How an existing SSH installation is detected and migrated without losing
  its server address, access token, camera settings, or autostart behavior.
- How disabling or removing the integration stops Obico and cleans up only
  files owned by the managed integration.

Paxx's current `extended-pkg` design uses a version-pinned archive URL and
SHA-256 digest. The firmware package definition and Firmware Config action
belong in the Paxx repository; this repository must not claim to complete
those firmware-side changes.

### 2. Prepare a managed release in this repository

- Add a reproducible managed-package build that uses an exact upstream Obico
  source revision and pinned dependency inputs. Do not build release assets
  from a moving `master` reference.
- Keep persistent config and runtime state outside the versioned package
  directory so package upgrades can replace application files safely.
- Provide a small, platform-neutral managed-mode contract for the package
  launcher. The package must not install a second autostart mechanism or
  compete with the firmware's service lifecycle.
- Publish an immutable, versioned `.tar.gz` or `.zip` release asset and a
  matching SHA-256 file. Record the source revision and build inputs in the
  release metadata.
- Add CI checks for archive structure, version metadata, and checksum
  generation before enabling tag-based publication. Keep release publication
  gated on review and printer validation.

The archive should contain the payload that Paxx's package manager installs,
not just a copy of `obico-install.sh`. The SSH installer remains a separate
entry point for manual setup and recovery.

### 3. Integrate and migrate in Paxx

Paxx can then add a package definition pinned to the tested release URL and
SHA-256, plus the firmware configuration and lifecycle hooks. The integration
should download only when enabled, start one Obico process, preserve user
configuration across upgrades, and stop cleanly when disabled.

Migration should be explicit and idempotent. It should back up the current
Obico config, stop the SSH-managed process, and remove the legacy Moonraker
include and component only after confirming they are the Obico files created
by this installer. It must not remove unrelated Moonraker components or user
configuration.

### 4. Validate before changing the recommended install path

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
