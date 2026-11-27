#!/usr/bin/env bash
set -euo pipefail

script="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/sing-box.sh"
tmp_dir=$(mktemp -d)
trap 'rm -rf "$tmp_dir"' EXIT
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
for name in atomic_write_file is_valid_subscription_token is_valid_subscription_domain \
    is_valid_subscription_path is_valid_http_subscription_path reset_subscription_state \
    load_subscription_state save_subscription_state render_nginx_subscription_location \
    render_nginx_subscription_server get_nginx_subscription_port get_nginx_subscription_paths \
    classify_nginx_subscription_config validate_managed_subscription_runtime \
    select_nginx_http_subscription_path build_https_subscription_url \
    resolve_subscription_source_url resolve_installed_subscription_source_url \
    subscription_frontend_snapshot_file_digest verify_started_https_subscription \
    upgrade_nginx_subscription_cache apply_nginx_subscription_config \
    update_cf_https_subscription_origin _start_subscription_service_locked \
    _restart_subscription_service_locked get_fixed_argo_subscription_domain \
    disable_open_sub; do
    source <(sed -n "/^${name}() {/,/^}/p" "$script")
done
work_dir="$tmp_dir/work"
conf_dir="$work_dir/conf"
client_dir="$work_dir/url.txt"
subscription_state_file="$work_dir/subscription.conf"
NGINX_SUBSCRIPTION_CONF="$tmp_dir/sing-box.conf"
mkdir -p "$conf_dir"
purple=''; re=''
green() { printf '%s\n' "$*"; }
red() { printf '%s\n' "$*" >&2; }
yellow() { printf '%s\n' "$*"; }
purple() { :; }
skyblue() { :; }
clear() { :; }
get_subscription_host() { printf 'unexpected IP query\n' >> "$tmp_dir/ip-queries"; return 1; }

write_https_fixture() {
    reset_subscription_state
    SUB_TOKEN=00000000000000000000000000000000
    SUB_HTTP_PATH="/$SUB_TOKEN"
    SUB_HTTPS_ENABLED=1
    SUB_HTTPS_DOMAIN=sub.example.test
    SUB_HTTPS_DOMAIN_MODE="${1:-separate}"
    SUB_HTTPS_PATH="/$SUB_TOKEN"
    [ "$SUB_HTTPS_DOMAIN_MODE" != reuse ] || SUB_HTTPS_PATH="/sub/$SUB_TOKEN"
    SUB_TUNNEL_MODE=local
    SUB_HTTPS_VERIFIED_AT=2026-01-01T00:00:00Z
    save_subscription_state
    render_nginx_subscription_server 18081 "$SUB_HTTP_PATH" "$SUB_HTTPS_PATH" 0 > "$NGINX_SUBSCRIPTION_CONF"
}

for domain_mode in separate reuse; do
    write_https_fixture "$domain_mode"
    validate_managed_subscription_runtime "$NGINX_SUBSCRIPTION_CONF" https || fail "$domain_mode HTTPS rejected"
    validate_managed_subscription_runtime "$NGINX_SUBSCRIPTION_CONF" any || fail "$domain_mode runtime rejected"
    if validate_managed_subscription_runtime "$NGINX_SUBSCRIPTION_CONF" http; then fail 'HTTPS runtime accepted as HTTP-only'; fi
    [[ "$(resolve_installed_subscription_source_url)" == "https://sub.example.test$SUB_HTTPS_PATH" ]] || fail 'HTTPS URL requires a public-IP query'
    [[ ! -e "$tmp_dir/ip-queries" ]] || fail 'HTTPS lookup queried the server public IP'
    sed '/^        open_file_cache off;$/d' "$NGINX_SUBSCRIPTION_CONF" > "$tmp_dir/old.conf"
    classify_nginx_subscription_config "$tmp_dir/old.conf" || fail 'exact older managed template rejected'
    sed 's|alias /etc/sing-box/sub.txt;|alias /opt/custom/sub.txt;|' "$tmp_dir/old.conf" > "$tmp_dir/custom.conf"
    if classify_nginx_subscription_config "$tmp_dir/custom.conf"; then fail 'custom Nginx config adopted'; fi
done
write_https_fixture separate
cp "$subscription_state_file" "$tmp_dir/valid-state"
sed -i 's|SUB_HTTPS_PATH=/|SUB_HTTPS_PATH=/sub/|' "$subscription_state_file"
if validate_managed_subscription_runtime "$NGINX_SUBSCRIPTION_CONF" https; then fail 'missing HTTPS location accepted'; fi
cp "$tmp_dir/valid-state" "$subscription_state_file"
sed -i '/SUB_HTTPS_VERIFIED_AT=/d' "$subscription_state_file"
if validate_managed_subscription_runtime "$NGINX_SUBSCRIPTION_CONF" https; then fail 'unverified HTTPS state accepted'; fi
rm "$subscription_state_file"
if validate_managed_subscription_runtime "$NGINX_SUBSCRIPTION_CONF" https; then fail 'missing HTTPS state accepted'; fi

# Changing a stopped origin preserves the historical public-URL verification;
# starting or restarting it performs a fresh content check.
write_https_fixture separate
apply_local_tunnel_subscription_rule() { printf '%s|%s\n' "$3" "$6" >> "$tmp_dir/origins"; }
update_cf_https_subscription_origin 18082 0 || fail 'stopped-origin port update rejected its own state'
load_subscription_state
[[ "$SUB_HTTPS_VERIFIED_AT" == 2026-01-01T00:00:00Z ]] || fail 'stopped origin falsely updated or erased last verification'
[[ "$(cat "$tmp_dir/origins")" == '18082|' ]] || fail 'stopped-origin update tried public verification'

NGINX_ACTIVE=0
VERIFY_STATUS=0
NGINX_TEST_STATUS=0
command_exists() { [ "$1" = nginx ]; }
ipv6_socket_available() { return 1; }
nginx() { [ "$1" = -t ] && return "$NGINX_TEST_STATUS"; }
detect_usable_init_system() { printf 'systemd\n'; }
systemctl() { :; }
nginx_service_is_active() { [ "$NGINX_ACTIVE" = 1 ]; }
start_nginx() { NGINX_ACTIVE=1; }
restart_nginx() { NGINX_ACTIVE=1; }
stop_nginx_checked() { NGINX_ACTIVE=0; }
verify_https_subscription() {
    printf '%s\n' "$1" >> "$tmp_dir/verifications"
    return "$VERIFY_STATUS"
}
sed '/^        open_file_cache off;$/d' "$NGINX_SUBSCRIPTION_CONF" > "$tmp_dir/legacy.conf"
cp "$tmp_dir/legacy.conf" "$NGINX_SUBSCRIPTION_CONF"
NGINX_TEST_STATUS=1
before=$(sha256sum "$NGINX_SUBSCRIPTION_CONF")
if _start_subscription_service_locked > /dev/null 2>&1; then fail 'failed legacy config upgrade reported success'; fi
[[ "$before" == "$(sha256sum "$NGINX_SUBSCRIPTION_CONF")" && "$NGINX_ACTIVE" = 0 ]] ||
    fail 'failed legacy config upgrade changed the old config or service state'
NGINX_TEST_STATUS=0
_start_subscription_service_locked > "$tmp_dir/start-output" || fail 'valid separate HTTPS failed to start'
grep -Fq 'open_file_cache off;' "$NGINX_SUBSCRIPTION_CONF" || fail 'starting legacy config did not disable inode caching'
[[ "$NGINX_ACTIVE" = 1 ]] || fail 'subscription service was not started'
grep -Fq "https://sub.example.test/$SUB_TOKEN" "$tmp_dir/start-output" || fail 'start displayed HTTP instead of HTTPS'
[[ ! -e "$tmp_dir/ip-queries" ]] || fail 'start required a public IP despite enabled HTTPS'
load_subscription_state
[[ "$SUB_HTTPS_VERIFIED_AT" != 2026-01-01T00:00:00Z ]] || fail 'successful start did not refresh last content check'

write_https_fixture separate
before=$(sha256sum "$subscription_state_file")
NGINX_ACTIVE=0; VERIFY_STATUS=1
if _start_subscription_service_locked > /dev/null 2>&1; then fail 'start reported success after bad HTTPS content'; fi
[[ "$NGINX_ACTIVE" = 0 ]] || fail 'failed verification left a previously stopped service running'
[[ "$before" == "$(sha256sum "$subscription_state_file")" ]] || fail 'failed verification changed persisted HTTPS state'
NGINX_ACTIVE=0; VERIFY_STATUS=0
if [ "$EUID" -eq 0 ]; then
    # Root bypasses mode bits, so inject the same write failure at the writer.
    atomic_write_file() { return 1; }
else
    chmod 500 "$work_dir"
fi
status=0
_start_subscription_service_locked > /dev/null 2>&1 || status=$?
chmod 700 "$work_dir"
source <(sed -n '/^atomic_write_file() {/,/^}/p' "$script")
[[ "$status" = 2 && "$NGINX_ACTIVE" = 0 ]] || fail 'failed verification-state save did not restore the stopped service'
[[ "$before" == "$(sha256sum "$subscription_state_file")" ]] || fail 'failed state save changed persisted HTTPS state'
NGINX_ACTIVE=1
VERIFY_STATUS=1
if _restart_subscription_service_locked > /dev/null 2>&1; then fail 'restart ignored bad HTTPS content'; fi
[[ "$NGINX_ACTIVE" = 1 ]] || fail 'failed restart verification stopped a previously active service'
VERIFY_STATUS=0
_restart_subscription_service_locked > "$tmp_dir/restart-output" || fail 'verified restart failed'
grep -Fq "https://sub.example.test/$SUB_TOKEN" "$tmp_dir/restart-output" || fail 'restart displayed HTTP instead of HTTPS'

# Changing only the Nginx port keeps the public HTTPS URL and needs no IP lookup.
check_singbox() { :; }
lsof() { :; }
reading() { case "$2" in choice) choice=3 ;; sub_port) sub_port=18082 ;; *) fail "unexpected prompt: $2" ;; esac; }
change_subscription_port_transaction() {
    render_nginx_subscription_server "$2" "$SUB_HTTP_PATH" "$SUB_HTTPS_PATH" 0 > "$1"
}
disable_open_sub < /dev/null > "$tmp_dir/port-output" || fail 'HTTPS port-change menu failed'
grep -Fq "https://sub.example.test/$SUB_TOKEN" "$tmp_dir/port-output" || fail 'port change displayed a new HTTP URL'
[[ ! -e "$tmp_dir/ip-queries" ]] || fail 'port-change output queried public IP'

# Existing fixed-node domains are reusable without retyping or adding DNS.
cat > "$work_dir/tunnel.yml" <<'EOF'
ingress:
  # sing-box-subscription:start
  - hostname: sub.example.test
    path: ^/old$
    service: http://127.0.0.1:18081
  # sing-box-subscription:end
  - hostname: node.example.test
    service: http://127.0.0.1:8001
  - service: http_status:404
EOF
[[ "$(get_fixed_argo_subscription_domain local)" == node.example.test ]] || fail 'local reuse selected a separate subscription hostname'
printf 'vless://id@edge.example.test:443?sni=Node.Example.Test&host=node.example.test&path=%%2Fvless-argo\n' > "$client_dir"
[[ "$(get_fixed_argo_subscription_domain remote)" == node.example.test ]] || fail 'remote fixed domain was not detected from the node'
sed -i 's/Node.Example.Test/temporary.trycloudflare.com/' "$client_dir"
if get_fixed_argo_subscription_domain remote; then fail 'temporary hostname was accepted as fixed'; fi
printf '%s\n' 'HTTPS runtime, stopped-origin, lifecycle, and preferred-link tests passed.'
