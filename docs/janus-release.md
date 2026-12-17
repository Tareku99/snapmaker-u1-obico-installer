# Janus assets for Snapmaker U1 Obico

The [combined release workflow](obico-package-release.md) reuses a verified
ARM64 runtime, its checksum and both matching source archives. The first
combined release imports them from the public Janus 1.4.3 release.
For subsequent releases with the same runtime, use the previous published
combined tag as `JANUS_ASSET_TAG`. No separate Janus release is needed.

## Building a new runtime

Review the upstream Janus commit and source checksum in
[`build-u1-janus.sh`](../scripts/build-u1-janus.sh). The script uses a
digest-pinned ARM64 Debian image and records the exact Debian package versions
it resolves. Review changes in the package manifest before approving a build.
Every change to the archive bytes gets a new revision.

## 2. Build and prepare a draft

From the repository root on a machine with Docker, use an empty output directory:

```bash
out=$(mktemp -d /tmp/obico-janus-release.XXXXXX)
bash scripts/build-u1-janus.sh "$out" &&
bash scripts/collect-janus-sources.sh "$out" &&
(cd "$out" && sha256sum -c obico-janus-u1-aarch64.tar.gz.sha256)
```

The build must start Janus in a clean ARM64 container and load the Streaming
and WebSockets plugins. Review `BUILD-INFO` and `PACKAGES` inside the runtime
archive. Check that the dependency source archive covers the package versions
in `PACKAGES`.

The combined draft includes these files.

| Asset | Contents |
| --- | --- |
| `obico-janus-u1-aarch64.tar.gz` | Private runtime, libraries, licenses, and build and package manifests |
| `obico-janus-u1-aarch64.tar.gz.sha256` | SHA-256 of the runtime archive |
| `janus-X.Y.Z-source.tar.gz` | The exact Janus source used for the build |
| `obico-janus-u1-debian-sources.tar` | The exact source packages for the bundled Debian libraries |

For a new build, update the installer digest and the manifest version and
source digests. The current workflow imports existing assets only. A fresh
runtime needs a new build input in the workflow before merging those pins.

## Test the exact candidate on the U1

Use a U1 with Paxx Extended Firmware and a self-hosted Obico server. Back up
the config and keep the printer idle for operations that restart Moonraker.
Copy the installer from the combined draft and the runtime archive from the draft to
`/tmp` on the printer. The installer verifies the archive against its pinned
checksum.

For an existing linked setup, run:

```bash
cd /tmp
bash obico-install.sh backup &&
bash obico-install.sh update --janus-bundle /tmp/obico-janus-u1-aarch64.tar.gz &&
bash obico-install.sh doctor
```

Record the installer commit, archive SHA-256, printer firmware version, and
results in the PR. All of these checks should pass:

1. The same printer returns online without linking again. When updating an
   already-enabled native video setup, the linked config matches its backup.
2. `doctor` verifies the pinned Janus runtime and can reach the U1's native
   H.264 endpoint.
3. Obico shows live video. After playback starts, compare visible motion
   against Fluidd for a minute. Obico should remain within two seconds of
   Fluidd and the delay should stay steady.
4. Run `bash obico-install.sh restore` twice, allowing the feed to start after
   each restart. Each time, confirm one Obico app, one Janus process from
   `/userdata/obico-janus/runtime`, and one FFmpeg sender for the U1 stream:

   ```bash
   pgrep -f '[m]oonraker_obico[.]app'
   for pid in $(pgrep -f '[j]anus.*--configs-folder'); do
     readlink "/proc/$pid/exe"
   done
   pgrep -f '[f]fmpeg.*stream[.]h264'
   ```

5. Run `bash tests/installer.sh` and require the PR's CI check to pass. The
   suite covers fresh install, config preservation, a rejected archive,
   rollback, and uninstall alongside a separate Janus installation. For the
   first public release, also test a fresh install on a clean U1 setup if one
   is available.

Keep a failed candidate unpublished. Fix the issue and assign a new revision
if the archive changes.

## Publish

Publish the combined draft after printer validation. Verify that the attached
installer downloads the runtime with `update --native-video` on an uncached
setup and the archive matches the installer pin.
