# Snapmaker U1 Obico third-party notices

The installer is distributed under LICENSE.md (MIT). Each bundled project
retains its own license and copyright notices.

* Moonraker-Obico (The Spaghetti Detective) ships as source under GNU AGPLv3.
  See LICENSE in the package and OBICO-PACKAGE-MANIFEST for the upstream
  commit. The U1 package omits precompiled Janus binaries for other boards.
  The installer applies U1 native video changes locally when enabled.
* Janus Gateway (Meetecho) ships under GNU GPLv3. Its runtime archive contains
  licenses/janus-gateway, BUILD-INFO and PACKAGES.
* Debian ARM64 libraries retain their individual terms. See licenses/ in the
  Janus archive for package copyright notices and common-licenses/ for
  referenced Debian license texts. PACKAGES lists binary and source versions.

Download obico-u1-sources.tar.gz beside the runtime at the same release for
the corresponding sources, Debian patches, notices, tests and build scripts.
The top-level obico-install.sh includes the U1 runtime changes. Run
`bash scripts/prepare-release.sh /tmp/u1-output` from the extracted source
directory on ARM64 Ubuntu with Docker, Git, Bash, GNU tar and Python 3.
Use a new output directory. The build downloads the pinned upstream sources
and resolves Debian packages from the configured mirrors. To inspect the
exact Debian versions used for this release, see PACKAGES.
Extract it and see scripts/build-u1-janus.sh for compiler options and the
ARM64 container image. The Debian source tar contains .dsc files and their
associated archives. Use dpkg-source -x on a .dsc to unpack a source package.
The shared libraries in the private runtime can be replaced when rebuilding
the package. Recompute the archive digests in a local copy of the installer
for a modified build. Python dependencies are installed separately by pip.
