#!/usr/bin/env bash
set -euo pipefail
out=${1:?Provide an empty output path}
mkdir "$out"
out=$(realpath "$out")
work=$(mktemp -d)
source package/obico-release.env
[[ "$RELEASE_VERSION" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]
grep -Fxq "INSTALLER_VERSION=\"$RELEASE_VERSION\"" obico-install.sh
git clone -q --depth 1 --branch "$OBICO_UPSTREAM_TAG" \
    https://github.com/TheSpaghettiDetective/moonraker-obico.git "$work/upstream"
[[ $(git -C "$work/upstream" rev-parse HEAD) == "$OBICO_COMMIT" ]]
pkg="obico-u1-$OBICO_UPSTREAM_TAG-r$OBICO_PACKAGE_REVISION"
root="moonraker-obico-${pkg#obico-u1-}"
src="$work/obico-u1-sources"
mkdir "$src"
bash scripts/build-obico-package.sh "$pkg" "$OBICO_UPSTREAM_TAG" "$work/upstream" "$src"
tar -xzf "$src/$pkg.tar.gz" -C "$work"
bash scripts/build-u1-janus.sh "$work/native"
bash scripts/collect-janus-sources.sh "$work/native"
runtime=obico-janus-u1-aarch64.tar.gz
(cd "$work/native" && sha256sum -c "$runtime.sha256")
read -r janus_hash _ < "$work/native/$runtime.sha256"
cp "$work/native/$runtime" "$work/$root/"
cp THIRD_PARTY_NOTICES.md LICENSE.md "$work/$root/"
cp "$work/native/janus-$JANUS_VERSION-source.tar.gz" "$work/native/obico-janus-u1-debian-sources.tar" "$src/"
printf '%s  %s\n' "$JANUS_SOURCE_SHA256" "$src/janus-$JANUS_VERSION-source.tar.gz" | sha256sum -c -
tar -xzf "$work/native/$runtime" -C "$src" licenses PACKAGES BUILD-INFO
tar -xOf "$src/obico-janus-u1-debian-sources.tar" debian-sources/PACKAGES | cmp - "$src/PACKAGES"
cp -r scripts tests package LICENSE.md THIRD_PARTY_NOTICES.md "$src/"
tar -czf "$out/obico-u1.tar.gz" -C "$work" "$root"
(cd "$out" && sha256sum obico-u1.tar.gz > obico-u1.tar.gz.sha256)
read -r hash _ < "$out/obico-u1.tar.gz.sha256"
sed -e "s/^RELEASE_SHA256=.*/RELEASE_SHA256=\"$hash\"/" \
    -e "s/^JANUS_RELEASE_SHA256=.*/JANUS_RELEASE_SHA256=\"$janus_hash\"/" \
    obico-install.sh > "$out/obico-install.sh"
bash -n "$out/obico-install.sh"
bash tests/installer.sh "$out"
cp "$out/obico-install.sh" "$src/"
tar -czf "$out/obico-u1-sources.tar.gz" -C "$work" obico-u1-sources
tar -tzf "$out/obico-u1-sources.tar.gz" >/dev/null
(cd "$out" && sha256sum -c obico-u1.tar.gz.sha256)
