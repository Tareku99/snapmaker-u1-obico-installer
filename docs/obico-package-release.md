# Obico source package releases

The release workflow packages an exact upstream Moonraker-Obico tag as a
versioned source archive, computes its SHA-256 checksum, and creates a draft
GitHub release. It does not publish the draft automatically; test the exact
assets on a U1 before publishing.

## Package manifest and automatic draft release

The pinned release inputs live in `package/obico-release.env`:

```bash
OBICO_UPSTREAM_TAG=v2.2.8
OBICO_PACKAGE_REVISION=1
```

When a change to this manifest is merged into `main`, the release workflow
checks out the exact upstream tag, builds the source archive, and creates a
draft GitHub release. Ordinary merges that do not change the manifest do not
create another package.

Change `OBICO_UPSTREAM_TAG` when packaging a new upstream Obico release. Increase
`OBICO_PACKAGE_REVISION` when rebuilding the same upstream version after a
change to the package contents or build process. Include the manifest update in
the same PR as any package builder change so the merge triggers the new build.

## Package tag format

Use `obico-u1-vX.Y.Z-rN`, where `vX.Y.Z` is an upstream
[`moonraker-obico` release tag](https://github.com/TheSpaghettiDetective/moonraker-obico/releases)
and `N` is this package build revision. For example,
`obico-u1-v2.2.8-r1` packages upstream `v2.2.8`. Increase `N` if the package
build changes while the upstream version stays the same.

The workflow derives the package tag from the manifest, such as
`obico-u1-v2.2.8-r1`. It creates that tag at the installer repository commit
that merged the manifest, then attaches:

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

1. Confirm the draft tag points at the reviewed installer commit and the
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
