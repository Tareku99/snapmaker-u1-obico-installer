# Release Snapmaker U1 Obico

Update package/obico-release.env and the matching INSTALLER_VERSION in
obico-install.sh. Use a fresh version for each public release. Pin the
upstream Obico tag and commit. Increment the package revision when the
packaging changes. Janus pins live in scripts/build-u1-janus.sh.

The release workflow runs scripts/prepare-release.sh on ARM64 Ubuntu.
It builds Janus from source, checks the plugins, collects Debian sources
and runs the installer with simulated printer services. PRs build without
publishing. A manifest change on main creates or refreshes a draft.

| Asset | Purpose |
| --- | --- |
| obico-install.sh | Installer with embedded package and Janus checksums |
| obico-u1.tar.gz | Obico source and optional ARM64 runtime |
| obico-u1.tar.gz.sha256 | Combined archive checksum |
| obico-u1-sources.tar.gz | Obico, Janus and Debian sources, notices and build scripts |

Verify the downloaded archive with `sha256sum -c obico-u1.tar.gz.sha256`.
Check the source archive includes the matching PACKAGES, Debian source
packages, Janus source, Obico package and licenses. Keep it publicly available
with the binaries. See [third-party notices](../THIRD_PARTY_NOTICES.md).

For physical validation use the [manual download steps](../README.md#install-or-update-from-a-versioned-package)
and [native video checklist](janus-release.md). Verify the public installer
and checksum after publication. Old installers with a retired Janus URL
must be replaced for fresh native video downloads.
