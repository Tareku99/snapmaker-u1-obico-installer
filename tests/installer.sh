#!/bin/bash
set -euo pipefail

repo_dir=$(cd "$(dirname "$0")/.." && pwd)
installer="$repo_dir/obico-install.sh"
installer_version=$(sed -n 's/^INSTALLER_VERSION="\(v[0-9.]*\)"$/\1/p' "$installer")
[ -n "$installer_version" ] || { printf 'Installer version missing.\n' >&2; exit 1; }
test_root=$(mktemp -d)
trap 'rm -rf -- "$test_root"' EXIT

fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

bash -n "$installer"
bash "$installer" --help > "$test_root/help"
grep -Fq 'Usage:' "$test_root/help"
if bash "$installer" --dry-run update --typo; then fail "unknown option accepted"; fi
if bash "$installer" --dry-run backup v4.0.0; then fail "unexpected version accepted"; fi
if bash "$installer" --dry-run update --no-link; then fail "install-only flag accepted"; fi

# Redirect printer paths into a fixture and stub the root check, network and
# printer services. The installer still moves, extracts and copies real files.
invoke() (
    source "$installer"
    # Legacy upstream fixtures exercise explicit source downloads.
    if [ -z "${CHECK_RELEASE:-}" ]; then
        OBICO_TAG_EXPLICIT=1
        fetch_release() {
            mkdir -p "$STAGING_DIR/mock"
            cp "$test_root/janus.tar.gz" "$STAGING_DIR/mock/obico-janus-u1-aarch64.tar.gz"
            tar -czf "$STAGING_DIR/obico-u1.tar.gz" -C "$STAGING_DIR" mock
        }
    fi
    USERDATA="$printer/userdata"
    OBICO_DIR="$USERDATA/moonraker-src"
    OBICO_LOGS="$USERDATA/obico-logs"
    OBICO_VENV="$USERDATA/obico-venv"
    OBICO_CFG="$OBICO_DIR/moonraker-obico.cfg"
    OBICO_VERSION_CFG="$USERDATA/obico-version.cfg"
    BACKUP_DIR="$USERDATA/obico-backup"
    INSTALL_LOCK="$USERDATA/.obico-installer.lock"
    JANUS_DIR="$USERDATA/obico-janus"
    JANUS_RUNTIME="$JANUS_DIR/runtime"
    EXTENDED_CONFIG="$printer/extended"
    MOONRAKER_EXTRA_CFG="$EXTENDED_CONFIG/moonraker/05_obico.cfg"
    MOONRAKER_COMPONENT="$printer/components/obico_starter.py"
    MOONRAKER_INIT="$printer/restart"
    PERSISTENCE_MARKER="$printer/oem/.debug"
    if [ -z "${CHECK_RELEASE:-}" ] && [ -f "$test_root/janus.tar.gz.sha256" ]; then
        read -r JANUS_RELEASE_SHA256 _ < "$test_root/janus.tar.gz.sha256"
    fi

    id() { printf '0\n'; }
    chown() { :; }
    pgrep() { return 1; }
    sleep() { :; }
    ip() { printf '    inet 192.0.2.10/24 scope global eth0\n'; }
    check_native_video_platform() { :; }
    curl() {
        while [ "$#" -gt 0 ]; do
            if [ "$1" = -o ]; then
                if [ -f "$printer/fail-download" ]; then return 1; fi
                if [ -n "${CHECK_RELEASE:-}" ]; then
                    cp "$CHECK_RELEASE/obico-u1.tar.gz" "$2"
                elif [[ "$2" = */janus.tar.gz ]]; then
                    cp "$test_root/janus.tar.gz" "$2"
                else
                    cp "$test_root/source.tar.gz" "$2"
                fi
                return
            fi
            shift
        done
        [ ! -f "$printer/fail-http" ]
    }
    python3() {
        if [ "$1" = -c ]; then return 0; fi
        if [ "$1" = - ]; then command python3 "$@"; return; fi
        [ "$1" = -m ] && [ "$2" = venv ] && [ "$3" = "$OBICO_VENV" ] ||
            return 1
        mkdir -p "$3/bin"
        cat > "$3/bin/python" <<EOF
#!/bin/bash
[ ! -f "$printer/fail-pip" ]
EOF
        chmod +x "$3/bin/python"
    }
    main "$@"
)

run() {
    # Keep errexit enabled in the child even when the caller expects failure.
    bash -e -c 'source "$1"; shift; invoke "$@"' _ "$test_root/fixture.sh" "$@"
}
declare -f invoke > "$test_root/fixture.sh"
export installer test_root

mkdir -p "$test_root/archive/obico/moonraker_obico"
touch "$test_root/archive/obico/requirements.txt"
cat > "$test_root/archive/obico/moonraker_obico/webcam_stream.py" <<'EOF'
from .janus_config_builder import build_janus_config
JANUS_SERVER = os.getenv('JANUS_SERVER', '127.0.0.1')

def h264_copy(self, webcam):
    self.start_ffmpeg(1234, f'-re -i {webcam.h264_http_url} -c:v copy')

def ffmpeg_pid_file_path(self, rtp_port):
    return '/tmp/obico-ffmpeg-{rtp_port}.pid'.format(rtp_port=rtp_port)

def kill_ffmpeg_if_running(self, rtc_port):
    with open(self.ffmpeg_pid_file_path(rtc_port)) as pid_file:
            subprocess.run(['kill', pid_file.read()], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
EOF
cat > "$test_root/archive/obico/moonraker_obico/janus_config_builder.py" <<'EOF'
PRECOMPILED_DIR, REQUESTED_PRECOMPILED_VARIANT, CHOSEN_PRECOMPILED_VARIANT = find_precompiled_dir()

def build_janus_config(relay):
    (janus_bin_path, system_janus_lib_path) = find_system_janus_paths()
EOF
cat > "$test_root/archive/obico/moonraker_obico/janus.py" <<'EOF'
JANUS_SERVER = os.getenv('JANUS_SERVER', '127.0.0.1')

class JanusConn:
    def start(self, janus_bin_path, ld_lib_path):
        if os.getenv('JANUS_SERVER', '').strip() != '':
            _logger.warning('Using an external Janus gateway. Not starting the built-in Janus gateway.')
            self.start_janus_ws()
            return

        def run_janus_forever():
            env={'LD_LIBRARY_PATH': ld_lib_path + ':' + os.environ.get('LD_LIBRARY_PATH', '')}

        self.kill_janus_if_running()
        run_in_thread(run_janus_forever)

    def janus_pid_file_path(self):
        return '/tmp/obico-janus-{janus_port}.pid'.format(janus_port=self.janus_port)

    def kill_janus_if_running(self):
        try:
            with open(self.janus_pid_file_path(), 'r') as pid_file:
                subprocess.run(['kill', pid_file.read()], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except Exception:
            pass
EOF
python3 - "$test_root" <<'PY'
from pathlib import Path
import sys
import tarfile

root = Path(sys.argv[1])
with tarfile.open(root / "source.tar.gz", "w:gz",
                  pax_headers={"comment": "0123456789abcdef0123456789abcdef01234567"}) as archive:
    archive.add(root / "archive/obico", arcname="obico")
PY

new_printer() {
    printer="$test_root/$1"
    export printer
    mkdir -p "$printer/userdata" "$printer/oem" "$printer/extended/moonraker" "$printer/components"
    touch "$printer/extended/extended2.cfg"
    cat > "$printer/restart" <<'EOF'
#!/bin/bash
printf '%s\n' "$1" >> "$printer/restarts"
EOF
    chmod +x "$printer/restart"
}

existing_install() {
    mkdir -p "$printer/userdata/moonraker-src" "$printer/userdata/obico-venv/bin" "$printer/userdata/obico-logs"
    printf '[server]\nauth_token = existing-token\n' > "$printer/userdata/moonraker-src/moonraker-obico.cfg"
    printf 'old source\n' > "$printer/userdata/moonraker-src/old-source"
    printf 'old python\n' > "$printer/userdata/obico-venv/bin/python"
    printf 'old logs\n' > "$printer/userdata/obico-logs/moonraker-obico.log"
    printf 'version = old\n' > "$printer/userdata/obico-version.cfg"
    printf 'old component\n' > "$printer/components/obico_starter.py"
    printf '[obico_starter]\n' > "$printer/extended/moonraker/05_obico.cfg"
}

assert_old_install() {
    grep -Fqx 'auth_token = existing-token' "$printer/userdata/moonraker-src/moonraker-obico.cfg"
    grep -Fqx 'old source' "$printer/userdata/moonraker-src/old-source"
    grep -Fqx 'old python' "$printer/userdata/obico-venv/bin/python"
    grep -Fqx 'version = old' "$printer/userdata/obico-version.cfg"
    grep -Fqx 'old component' "$printer/components/obico_starter.py"
    grep -Fqx '[obico_starter]' "$printer/extended/moonraker/05_obico.cfg"
    [ -z "$(find "$printer/userdata" -maxdepth 1 -name '.obico-install*' -print)" ]
}

if [ -n "${1:-}" ]; then
    export CHECK_RELEASE="$1"
    installer="$1/obico-install.sh"
    new_printer combined
    printf '2\nhttp://192.0.2.20:3334\n' | run install --no-link --no-autostart --native-video
    [ -x "$printer/userdata/obico-janus/runtime/bin/janus" ]
    run update
    run restore
    grep -q '^package = obico-u1-' "$printer/userdata/obico-version.cfg"
    run version > "$test_root/combined-version"
    grep -Fqx "[obico] Installed Obico: $(sed -n 's/^version = //p' "$printer/userdata/obico-version.cfg") ($(cut -c 1-12 <<< "$(sed -n 's/^commit = //p' "$printer/userdata/obico-version.cfg")"))" "$test_root/combined-version"
    grep -Fq '[obico] Installed package: obico-u1-' "$test_root/combined-version"
    mkdir "$test_root/corrupt"
    cp "$1/obico-u1.tar.gz" "$test_root/corrupt/"
    printf 'bad' >> "$test_root/corrupt/obico-u1.tar.gz"
    CHECK_RELEASE="$test_root/corrupt"
    if run update; then fail "corrupted combined release accepted"; fi
    run restore
    exit 0
fi

new_printer dry-run
run version > "$test_root/no-version"
grep -Fqx '[obico] Installed Obico: not installed' "$test_root/no-version"
existing_install
run version > "$test_root/version"
grep -Fqx "[obico] Installer version: $installer_version" "$test_root/version"
grep -Fqx '[obico] Installed Obico: old' "$test_root/version"
run --version > "$test_root/version-alias"
cmp "$test_root/version" "$test_root/version-alias"
mv "$printer/userdata/obico-version.cfg" "$test_root/old-version.cfg"
run version > "$test_root/unknown-version"
grep -Fqx '[obico] Installed Obico: unknown (version metadata missing)' "$test_root/unknown-version"
mv "$test_root/old-version.cfg" "$printer/userdata/obico-version.cfg"
cp -a "$printer" "$test_root/before"
for command in install update uninstall backup restore; do
    run --dry-run "$command" </dev/null
done
diff -r "$test_root/before" "$printer"

# Exercise the verified package path with the same manifest format as a release.
package_root="$test_root/package/moonraker-obico-v2.2.8-r2"
mkdir -p "$package_root"
cp -R "$test_root/archive/obico/." "$package_root/"
cat > "$package_root/OBICO-PACKAGE-MANIFEST" <<'EOF'
format=1
package_tag=obico-u1-v2.2.8-r2
package_version=v2.2.8-r2
upstream_repository=https://github.com/TheSpaghettiDetective/moonraker-obico.git
upstream_tag=v2.2.8
upstream_commit=3b0b6ca28c260dda1ce67a46c76679bbcf73f05b
EOF
tar -czf "$test_root/package.tar.gz" -C "$test_root/package" moonraker-obico-v2.2.8-r2
sha256sum "$test_root/package.tar.gz" > "$test_root/package.tar.gz.sha256"
new_printer packaged
printf '1\n' | CHECK_RELEASE="$test_root" run install --no-link --no-autostart \
    --obico-bundle "$test_root/package.tar.gz" > "$test_root/package-install"
grep -Fqx '[obico] Selected Obico: v2.2.8 (3b0b6ca28c26)' "$test_root/package-install"
CHECK_RELEASE="$test_root" run version > "$test_root/package-version"
grep -Fqx '[obico] Installed Obico: v2.2.8 (3b0b6ca28c26)' "$test_root/package-version"
grep -Fqx '[obico] Installed package: obico-u1-v2.2.8-r2' "$test_root/package-version"

new_printer fresh
printf '1\n' | run install --no-link --no-autostart
grep -Fqx 'url = https://app.obico.io' "$printer/userdata/moonraker-src/moonraker-obico.cfg"
[ -x "$printer/userdata/obico-venv/bin/python" ]
[ -f "$printer/oem/.debug" ]
[ ! -f "$printer/extended/moonraker/05_obico.cfg" ]
[ -x "$printer/userdata/obico-install.sh" ]
cmp "$installer" "$printer/userdata/obico-install.sh"
grep -Fqx 'commit = 0123456789abcdef0123456789abcdef01234567' "$printer/userdata/obico-version.cfg"
run version > "$test_root/installed-version"
grep -Fqx '[obico] Installed Obico: master (0123456789ab)' "$test_root/installed-version"
grep -Fqx "[obico] Installed with: $installer_version" "$test_root/installed-version"
printf '\n# Older installer copy\n' >> "$printer/userdata/obico-install.sh"
run update v4.0.0 > "$test_root/update-output"
grep -Fqx '[obico] Updating Obico: master (0123456789ab) -> v4.0.0' "$test_root/update-output"
grep -Fqx '[obico] Selected Obico: v4.0.0 (0123456789ab)' "$test_root/update-output"
grep -Fqx '[obico] Installed Obico: v4.0.0 (0123456789ab)' "$test_root/update-output"
[ ! -f "$printer/extended/moonraker/05_obico.cfg" ]
cmp "$installer" "$printer/userdata/obico-install.sh"

new_printer existing
existing_install
mkdir "$printer/userdata/.obico-installer.lock"
if run update; then fail "second operation acquired the lock"; fi
rmdir "$printer/userdata/.obico-installer.lock"
assert_old_install

if printf 'n\n' | run install; then fail "reinstall ignored cancellation"; fi
assert_old_install

for fault in download pip http; do
    touch "$printer/fail-$fault"
    if run update v4.0.0; then fail "update succeeded despite $fault failure"; fi
    assert_old_install
    rm -- "$printer/fail-$fault"
done

run update v4.0.0
grep -Fqx 'auth_token = existing-token' "$printer/userdata/moonraker-src/moonraker-obico.cfg"
grep -Fqx 'version = v4.0.0' "$printer/userdata/obico-version.cfg"
grep -Fqx 'old component' "$printer/components/obico_starter.py"
[ ! -e "$printer/userdata/moonraker-src/old-source" ]
[ -x "$printer/userdata/obico-venv/bin/python" ]

rm -- "$printer/components/obico_starter.py" "$printer/userdata/obico-install.sh"
run restore
cmp "$installer" "$printer/userdata/obico-install.sh"
rm -- "$printer/components/obico_starter.py"
installer="$printer/userdata/obico-install.sh" run restore
python3 -m py_compile "$printer/components/obico_starter.py"
grep -Fqx 'auth_token = existing-token' "$printer/userdata/moonraker-src/moonraker-obico.cfg"

touch "$printer/userdata/obico-backup"
if printf 'y\n' | run uninstall --keep-config; then fail "uninstall continued after backup failed"; fi
grep -Fqx 'auth_token = existing-token' "$printer/userdata/moonraker-src/moonraker-obico.cfg"
[ -x "$printer/userdata/obico-venv/bin/python" ]
rm -- "$printer/userdata/obico-backup"

printf 'y\n' | run uninstall --keep-config
grep -Fqx 'auth_token = existing-token' "$printer/userdata/obico-backup/moonraker-obico.cfg"
[ "$(stat -c '%a' "$printer/userdata/obico-backup")" = 700 ]
[ -f "$printer/userdata/obico-logs/moonraker-obico.log" ]
[ ! -e "$printer/userdata/moonraker-src" ]
[ ! -e "$printer/userdata/obico-venv" ]
[ ! -e "$printer/components/obico_starter.py" ]
[ ! -e "$printer/extended/moonraker/05_obico.cfg" ]

new_printer backup
existing_install
rm -rf -- "$printer/userdata/obico-logs"
run backup
grep -Fqx 'auth_token = existing-token' "$printer/userdata/obico-backup/moonraker-obico.cfg"
grep -Fqx 'version = old' "$printer/userdata/obico-backup/obico-version.cfg"

janus_fixture="$test_root/janus"
mkdir -p "$janus_fixture/bin" "$janus_fixture/lib/janus/plugins" "$janus_fixture/lib/janus/transports"
printf '#!/bin/bash\nprintf "Janus test bundle\\n"\n' > "$janus_fixture/bin/janus"
chmod +x "$janus_fixture/bin/janus"
touch "$janus_fixture/lib/janus/plugins/libjanus_streaming.so" "$janus_fixture/lib/janus/transports/libjanus_websockets.so"
janus_archive="$test_root/janus.tar.gz"
tar -czf "$janus_archive" -C "$janus_fixture" bin lib
sha256sum "$janus_archive" > "$janus_archive.sha256"

new_printer native
mkdir -p "$printer/userdata/obico-janus/another-service"
touch "$printer/userdata/obico-janus/another-service/keep"
printf '2\nhttp://192.0.2.20:3334\n' | run install --no-link --no-autostart --native-video
native_config="$printer/userdata/moonraker-src/moonraker-obico.cfg"
private_runtime="$printer/userdata/obico-janus/runtime"
native_module="$printer/userdata/moonraker-src/moonraker_obico"
grep -Fqx 'native_video = true' "$printer/userdata/obico-version.cfg"
grep -Fqx 'stream_mode = h264_copy' "$native_config"
grep -Fqx 'h264_http_url = http://127.0.0.1/webcam/stream.h264' "$native_config"
[ -x "$private_runtime/bin/janus" ]
grep -Fq "'$private_runtime', None, None" "$native_module/janus_config_builder.py"
grep -Fq '(janus_bin_path, system_janus_lib_path) = (None, None)' "$native_module/janus_config_builder.py"
grep -Fq "f'-i {webcam.h264_http_url} -c:v copy'" "$native_module/webcam_stream.py"
grep -Fq "JANUS_SERVER = '127.0.0.1'" "$native_module/janus.py"
grep -Fq "env={'LD_LIBRARY_PATH': ld_lib_path}" "$native_module/janus.py"
grep -Fq 'is_port_open(JANUS_SERVER, self.janus_port)' "$native_module/janus.py"
grep -Fq 'os.getpgid(pid) != os.getpgrp()' "$native_module/janus.py"
grep -Fq 'os.getpgid(pid) != os.getpgrp()' "$native_module/webcam_stream.py"
cp "$native_config" "$test_root/native-before.cfg"
run update
cmp "$native_config" "$test_root/native-before.cfg"
grep -Fq "'$private_runtime', None, None" "$native_module/janus_config_builder.py"

run restore
printf '# Modified runtime\n' >> "$private_runtime/bin/janus"
if run restore; then fail "a modified Janus runtime was accepted"; fi
run update
cmp "$private_runtime/bin/janus" "$janus_fixture/bin/janus"

cat > "$printer/components/obico_starter.py" <<EOF
class LegacyStarter:
    def start(self):
        subprocess.Popen(
            ["$printer/userdata/obico-venv/bin/python", "-m", "moonraker_obico.app"])

    async def close(self):
        if self.process is not None:
            self.process.terminate()
EOF
printf '[obico_starter]\n' > "$printer/extended/moonraker/05_obico.cfg"
run update
grep -Fq 'start_new_session=True' "$printer/components/obico_starter.py"
cmp "$native_config" "$test_root/native-before.cfg"

python3 - "$printer/components/obico_starter.py" "$test_root/child.pid" <<'PY'
import asyncio
import os
from pathlib import Path
import runpy
import signal
import subprocess
import sys

starter_type = runpy.run_path(sys.argv[1])["ObicoStarter"]
class Config:
    def get_server(self):
        return self

    def register_event_handler(self, name, callback):
        pass

async def check():
    starter = starter_type(Config())
    child_file = Path(sys.argv[2])
    leader = subprocess.Popen([
        sys.executable, "-c",
        "import pathlib, subprocess, sys, time; "
        "child = subprocess.Popen([sys.executable, '-c', 'import time; time.sleep(30)']); "
        "pathlib.Path(sys.argv[1]).write_text(str(child.pid)); time.sleep(30)",
        str(child_file),
    ], start_new_session=True)
    try:
        for _ in range(50):
            if child_file.exists() and child_file.stat().st_size:
                break
            await asyncio.sleep(0.02)
        child = int(child_file.read_text())
        starter.process = leader
        await starter.close()
        status = Path(f"/proc/{child}/stat")
        try:
            state = status.read_text().rsplit(") ", 1)[1].split()[0]
        except FileNotFoundError:
            state = "exited"
        assert state in {"Z", "exited"}, f"Obico child {child} was left running"
        assert leader.poll() is not None
    finally:
        try:
            os.killpg(leader.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        leader.wait(timeout=2)

asyncio.run(check())
PY

touch "$private_runtime/previous-runtime"
touch "$printer/fail-http"
if run update --janus-bundle "$janus_archive"; then fail "native update succeeded despite Moonraker failure"; fi
[ -f "$private_runtime/previous-runtime" ]
cmp "$native_config" "$test_root/native-before.cfg"
grep -Fq "'$private_runtime', None, None" "$native_module/janus_config_builder.py"
rm -- "$printer/fail-http"

new_printer native-cloud
if printf '1\n' | run install --no-link --janus-bundle "$janus_archive"; then
    fail "self-hosted native video settings were applied to Obico Cloud"
fi
[ ! -e "$printer/userdata/obico-janus" ]
[ ! -e "$printer/userdata/moonraker-src" ]
printer="$test_root/native"
export printer

unapproved="$test_root/unapproved.tar.gz"
cp "$janus_archive" "$unapproved"
printf 'Unapproved archive' >> "$unapproved"
sha256sum "$unapproved" > "$unapproved.sha256"
if run update --janus-bundle "$unapproved"; then fail "an unapproved Janus archive and checksum were accepted"; fi
cmp "$native_config" "$test_root/native-before.cfg"
[ -x "$private_runtime/bin/janus" ]

printf 'y\n' | run uninstall --keep-config
[ ! -e "$private_runtime" ]
[ -f "$printer/userdata/obico-janus/another-service/keep" ]
grep -Fqx 'stream_mode = h264_copy' "$printer/userdata/obico-backup/moonraker-obico.cfg"

new_printer janus-conflict
mkdir -p "$printer/userdata/obico-janus/runtime"
touch "$printer/userdata/obico-janus/runtime/foreign"
if printf '2\nhttp://192.0.2.20:3334\n' | run install --no-link --native-video; then
    fail "an unmanaged Janus runtime was overwritten"
fi
printf 'y\n' | run uninstall
[ -f "$printer/userdata/obico-janus/runtime/foreign" ]

printf 'Installer regression checks passed.\n'
