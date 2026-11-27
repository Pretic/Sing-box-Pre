#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
script="$repo_root/sing-box.sh"
tmp_dir=$(mktemp -d)
trap 'rm -rf "$tmp_dir"' EXIT
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

# Run the real shortcut installer through the documented process-substitution
# entry. Only the download and host-facing alias cleanup use fixture stubs.
fixture="$tmp_dir/streamed-installer.sh"
for name in atomic_write_secret_file write_local_manager_wrapper create_shortcut update_local_manager; do
    sed -n "/^${name}() {/,/^}/p" "$script" >> "$fixture"
done
cat >> "$fixture" <<'EOF'
green() { :; }
yellow() { :; }
red() { printf '%s\n' "$*" >&2; }
remove_legacy_sb_binary_aliases() { :; }
curl() {
    local output=''
    while [ "$#" -gt 0 ]; do
        if [ "$1" = -o ]; then output="$2"; shift 2; else shift; fi
    done
    [ -n "$output" ] || return 1
    printf 'download\n' >> "$DOWNLOAD_LOG"
    cp "$DOWNLOAD_PAYLOAD" "$output" || return 1
    return "${DOWNLOAD_STATUS:-0}"
}
create_shortcut "$SHORTCUT_FIXTURE_ROOT"
EOF

export SHORTCUT_FIXTURE_ROOT="$tmp_dir/install"
export DOWNLOAD_PAYLOAD="$tmp_dir/downloaded-manager.sh"
export DOWNLOAD_LOG="$tmp_dir/download.log"
unset MANAGER_SOURCE_SCRIPT
cat > "$DOWNLOAD_PAYLOAD" <<'EOF'
#!/bin/bash
dispatch_cli_action() {
    printf 'downloaded manager:%s\n' "$*"
}
update_shortcut() {
    :
}
menu() {
    :
}
dispatch_cli_action "$1"
EOF

bash <(cat "$fixture") || fail 'streamed installer failed'
manager="$SHORTCUT_FIXTURE_ROOT/usr/local/lib/sing-box-pre/sing-box.sh"
wrapper="$SHORTCUT_FIXTURE_ROOT/etc/sing-box/sb.sh"
cmp "$DOWNLOAD_PAYLOAD" "$manager" || fail 'streamed entry installed an empty or partial manager'
[[ "$("$SHORTCUT_FIXTURE_ROOT/usr/local/bin/sb" --help)" == 'downloaded manager:--help' ]] ||
    fail 'installed shortcut could not run the downloaded manager'
[[ "$(wc -l < "$DOWNLOAD_LOG")" -eq 1 ]] || fail 'streamed entry did not use the validated download once'
before=$(sha256sum "$manager" "$wrapper")

# A failed download, even with a partial response body, must preserve the
# working local manager and both wrapper targets.
export DOWNLOAD_STATUS=22
if bash <(cat "$fixture"); then fail 'failed download reported installation success'; fi
[[ "$before" == "$(sha256sum "$manager" "$wrapper")" ]] || fail 'failed download changed the working manager or wrapper'
[[ "$("$SHORTCUT_FIXTURE_ROOT/usr/local/bin/sb" --help)" == 'downloaded manager:--help' ]] ||
    fail 'failed download broke the existing shortcut'

export DOWNLOAD_STATUS=0
printf '#!/bin/bash\n' > "$DOWNLOAD_PAYLOAD"
if bash <(cat "$fixture"); then fail 'incomplete downloaded manager was accepted'; fi
[[ "$before" == "$(sha256sum "$manager" "$wrapper")" ]] || fail 'invalid download changed the working installation'

printf '%s\n' 'Streamed manager installation and download failure tests passed.'
