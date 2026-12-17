# Snapmaker U1 Obico releases

**Release Snapmaker U1 Obico** assembles a single draft named
**Snapmaker U1 Obico v2.2.0** for the first combined release.
The GitHub tag follows the installer version. The Obico and Janus versions
identify bundled components and can stay unchanged across installer releases.

## Prepare a release

1. Set `RELEASE_VERSION` in [the manifest](../package/obico-release.env) and
   `INSTALLER_VERSION` in the installer to the same new version.
2. Select the upstream Obico tag and package revision. Increase the revision
   if the package changes without a new upstream tag.
3. Select a published release containing the verified Janus assets using
   `JANUS_ASSET_TAG`. For a new runtime see the [Janus guide](janus-release.md).
4. Open a PR. The release check assembles the files without writing a draft.
   Merging the manifest into main creates a draft targeting that commit.
   For v2.2.0 the workflow converts the existing Obico draft in place.
5. Check the draft on a U1 before publishing. Keep earlier public releases
   available for older installers.

The eight assets include the installer, the three Obico files below, and
[the four Janus files](janus-release.md). The attached installer downloads
Janus from its own release after publication. For a private draft, supply
the downloaded runtime with `--janus-bundle`.

| Asset | Contents |
| --- | --- |
| `obico-u1-vX.Y.Z-rN.tar.gz` | Obico source in a versioned top-level directory, plus the package manifest |
| `obico-u1-vX.Y.Z-rN.tar.gz.sha256` | SHA-256 checksum for the archive |
| `obico-u1-vX.Y.Z-rN.manifest` | Package tag, upstream tag, source commit, and archive timestamp |

The archive has one leading directory named
`moonraker-obico-vX.Y.Z-rN`, matching `extended-pkg`'s default single-directory
strip behavior. A future Paxx package definition can pin this release URL and
checksum. The source archive does not define the firmware's start/stop
lifecycle or install Python dependencies by itself.

## Build locally

Check out the exact upstream tag and pass that checkout to the builder:

```bash
git clone --branch v2.2.8 --depth 1 \
  https://github.com/TheSpaghettiDetective/moonraker-obico.git /tmp/moonraker-obico
bash scripts/build-obico-package.sh \
  obico-u1-v2.2.8-r1 v2.2.8 /tmp/moonraker-obico /tmp/obico-release
```

The builder confirms the checkout points at the requested tag and has no
local changes. It normalizes file ordering, timestamps, and archive ownership
before creating the gzip tarball. Rebuilding from the same upstream tag and
package tag produces the same package bytes.

## Test the draft package with the SSH installer

Download the installer from this repository and all three release assets to
the printer. Keep the `.sha256` file beside the `.tar.gz`, then run the
installer as root while the printer is idle:

```bash
bash /tmp/obico-install.sh install \
  --obico-bundle /tmp/obico-u1-v2.2.8-r1.tar.gz
```

For an existing linked installation, use `update` instead of `install`. The
installer verifies the archive against its adjacent checksum file, checks the
package manifest, and records the upstream client tag and package tag in
`/userdata/obico-version.cfg`. Python dependencies are still installed on the
printer from the packaged `requirements.txt`.

To supply the expected digest directly, use
`--obico-bundle-sha256 <64-hex-character-sha256>`; this overrides reading the
adjacent sidecar file.

## Publish after printer validation

1. Confirm the draft targets the reviewed installer commit and the
   manifest records the intended upstream commit.
2. Download the archive and checksum from the draft release and verify them:

   ```bash
   cd /tmp/obico-release
   sha256sum -c obico-u1-v2.2.8-r1.tar.gz.sha256
   ```

3. Test a clean install and an update on a U1 with Paxx Extended Firmware.
   Confirm the printer link and camera settings survive the update, Obico
   starts once, and the installer rollback path remains available.
4. Publish the draft only after that validation. Keep previous package releases
   available for rollback.

This release can be prepared independently of Paxx firmware integration. It
supports verified installs through the existing SSH installer; Firmware Config
discovery and package-managed startup still require firmware-side support.
