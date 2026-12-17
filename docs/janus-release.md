# Native video validation

Janus is built as part of the [combined release](obico-package-release.md).
The build starts Janus in a clean ARM64 container and checks Streaming and
WebSockets. scripts/collect-janus-sources.sh retrieves source versions from
the packaged Debian inventory.

For a linked U1 with Paxx Extended and self-hosted Obico, copy the draft
installer, runtime package and checksum to /tmp. While idle, run as root:

~~~bash
cd /tmp
bash obico-install.sh backup
bash obico-install.sh update --obico-bundle /tmp/obico-u1.tar.gz --native-video
bash obico-install.sh doctor
~~~

Verify the same printer reconnects, H.264 playback stays within two seconds
of Fluidd over a minute, and camera settings survive an update. Run restore
twice and check for a single Obico, Janus and FFmpeg sender after each restart.
Check uninstall leaves unrelated Janus installations intact.
