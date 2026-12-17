#!/usr/bin/env bash
set -euo pipefail

out=${1:?Specify a new output directory}
mkdir "$out"
work=$(dirname "$out")
while IFS='=' read -r key value; do
    case "$key" in
        RELEASE_VERSION|OBICO_UPSTREAM_TAG|OBICO_PACKAGE_REVISION|JANUS_ASSET_TAG|JANUS_VERSION|JANUS_SOURCE_SHA256|DEBIAN_SOURCES_SHA256)
            [[ "$value" =~ ^[a-zA-Z0-9.-]+$ ]]
            printf -v "$key" '%s' "$value" ;;
        *) echo "Unexpected release setting $key" >&2; exit 1 ;;
    esac
done < package/obico-release.env
[[ "$RELEASE_VERSION" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]
[[ "$OBICO_PACKAGE_REVISION" =~ ^[1-9][0-9]*$ ]]
grep -Fxq "INSTALLER_VERSION=\"$RELEASE_VERSION\"" obico-install.sh
package="obico-u1-$OBICO_UPSTREAM_TAG-r$OBICO_PACKAGE_REVISION"
git clone --quiet --branch "$OBICO_UPSTREAM_TAG" --depth 1 \
    https://github.com/TheSpaghettiDetective/moonraker-obico.git "$work/upstream"
bash scripts/build-obico-package.sh "$package" "$OBICO_UPSTREAM_TAG" "$work/upstream" "$out"

base=https://github.com/Tareku99/snapmaker-u1-obico-installer/releases/download
runtime=obico-janus-u1-aarch64.tar.gz
src="janus-$JANUS_VERSION-source.tar.gz"
deps=obico-janus-u1-debian-sources.tar
for file in "$runtime" "$runtime.sha256" "$src" "$deps"; do
    curl --fail --silent --show-error --location --retry 3 \
        "$base/$JANUS_ASSET_TAG/$file" -o "$out/$file"
done

pin=$(sed -n 's/^JANUS_RELEASE_SHA256="\([a-f0-9]\{64\}\)"$/\1/p' obico-install.sh)
[[ -n "$pin" ]]
(
    cd "$out"
    sha256sum -c "$package.tar.gz.sha256"
    printf '%s  %s\n' "$pin" "$runtime" "$JANUS_SOURCE_SHA256" "$src" \
        "$DEBIAN_SOURCES_SHA256" "$deps" | sha256sum -c -
    [[ "$(cat "$runtime.sha256")" == "$pin  $runtime" ]]
)

# Keep main's download working while the new release is private.
url="$base/$RELEASE_VERSION/$runtime"
sed "s|^JANUS_RELEASE_URL=.*|JANUS_RELEASE_URL=\"$url\"|" obico-install.sh > "$out/obico-install.sh"
grep -Fxq "JANUS_RELEASE_URL=\"$url\"" "$out/obico-install.sh"
bash -n "$out/obico-install.sh"
printf 'version=%s\n' "$RELEASE_VERSION" > "$work/release-vars"
cat > "$work/notes.md" <<EOF
Install Moonraker-Obico $OBICO_UPSTREAM_TAG on the Snapmaker U1 with Paxx Extended Firmware.
Janus $JANUS_VERSION adds optional native H.264 video for self-hosted Obico.

### Install or update

Download **obico-install.sh**, **$package.tar.gz** and its **.sha256** file
to /tmp on the printer. While idle, run as root over SSH.

~~~bash
cd /tmp
bash obico-install.sh install --obico-bundle $package.tar.gz
~~~

For a linked printer, replace **install** with **update**.
Add **--native-video** to download and verify Janus automatically.
The Janus and Debian source archives are for developers.

[Setup and recovery guide](https://github.com/Tareku99/snapmaker-u1-obico-installer/blob/$RELEASE_VERSION/README.md)
EOF
