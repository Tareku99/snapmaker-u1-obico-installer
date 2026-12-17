#!/usr/bin/env bash
set -Eeuo pipefail

usage() {
    cat >&2 <<'EOF'
Usage: build-obico-package.sh PACKAGE_TAG UPSTREAM_TAG SOURCE_CHECKOUT OUTPUT_DIR

Example:
  build-obico-package.sh obico-u1-v2.2.8-r1 v2.2.8 /src/moonraker-obico /tmp/release
EOF
    exit 2
}

[ "$#" -eq 4 ] || usage

package_tag="$1"
upstream_tag="$2"
source_checkout="$3"
output_dir="$4"

[[ "$package_tag" =~ ^obico-u1-v([0-9]+\.[0-9]+\.[0-9]+)-r([0-9]+)$ ]] ||
    { echo "Invalid Obico package tag: $package_tag" >&2; exit 2; }
upstream_version="${BASH_REMATCH[1]}"
[[ "$upstream_tag" == "v$upstream_version" ]] ||
    { echo "Package tag $package_tag must package upstream tag v$upstream_version." >&2; exit 2; }
[ -d "$source_checkout/.git" ] ||
    { echo "Upstream source checkout not found: $source_checkout" >&2; exit 2; }

source_commit="$(git -C "$source_checkout" rev-parse "${upstream_tag}^{commit}")"
head_commit="$(git -C "$source_checkout" rev-parse HEAD)"
[ "$source_commit" = "$head_commit" ] ||
    { echo "Source checkout HEAD does not match upstream tag $upstream_tag." >&2; exit 2; }
[ -z "$(git -C "$source_checkout" status --porcelain)" ] ||
    { echo "Upstream source checkout has uncommitted or untracked files." >&2; exit 2; }
[ -f "$source_checkout/requirements.txt" ] && [ -d "$source_checkout/moonraker_obico" ] ||
    { echo "Upstream checkout is missing expected Obico files." >&2; exit 2; }

mkdir -p "$output_dir"
output_dir="$(cd "$output_dir" && pwd -P)"
tmp_dir="$(mktemp -d "${TMPDIR:-/tmp}/obico-package.XXXXXX")"
trap 'rm -rf -- "$tmp_dir"' EXIT

package_version="${package_tag#obico-u1-}"
package_dir="moonraker-obico-$package_version"
package_root="$tmp_dir/$package_dir"
mkdir "$package_root"
git -C "$source_checkout" archive --format=tar "$upstream_tag" -- . \
    ':(exclude)moonraker_obico/bin/janus/precomplied' |
    tar -xf - -C "$package_root"

source_date_epoch="$(git -C "$source_checkout" show -s --format=%ct "$source_commit")"
cat > "$package_root/OBICO-PACKAGE-MANIFEST" <<EOF
format=1
package_tag=$package_tag
package_version=$package_version
upstream_repository=https://github.com/TheSpaghettiDetective/moonraker-obico.git
upstream_tag=$upstream_tag
upstream_commit=$source_commit
source_date_epoch=$source_date_epoch
EOF

archive_name="$package_tag.tar.gz"
archive_path="$output_dir/$archive_name"
tar --format=gnu --sort=name --mtime="@$source_date_epoch" \
    --owner=0 --group=0 --numeric-owner -C "$tmp_dir" -cf - "$package_dir" |
    gzip -n -9 > "$archive_path"
cp "$package_root/OBICO-PACKAGE-MANIFEST" "$output_dir/$package_tag.manifest"
(cd "$output_dir" && sha256sum "$archive_name" > "$archive_name.sha256")

tar -tzf "$archive_path" | grep -Fx "$package_dir/OBICO-PACKAGE-MANIFEST" >/dev/null ||
    { echo "Built archive is missing its package manifest." >&2; exit 1; }
printf 'Built %s from %s (%s)\n' "$archive_path" "$upstream_tag" "$source_commit"
