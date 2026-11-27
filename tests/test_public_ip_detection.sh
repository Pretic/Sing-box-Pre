#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
script="$repo_root/sing-box.sh"
tmp_dir=$(mktemp -d)
trap 'rm -rf "$tmp_dir"' EXIT
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
for name in is_valid_ipv4_address is_valid_ipv6_address format_url_host query_public_ip get_public_ipv4 get_public_ipv6 get_realip; do
    source <(sed -n "/^${name}() {/,/^}/p" "$script")
done

PRIMARY_BODY='' SECONDARY_BODY='' PRIMARY_STATUS=0 SECONDARY_STATUS=0
curl() {
    local url="${*: -1}"
    printf '%s\n' "$url" >> "$tmp_dir/requests"
    case "$url" in
        https://api.ipify.org|https://api64.ipify.org)
            printf '%s' "$PRIMARY_BODY"; return "$PRIMARY_STATUS" ;;
        https://ipv4.icanhazip.com|https://ipv6.icanhazip.com)
            printf '%s' "$SECONDARY_BODY"; return "$SECONDARY_STATUS" ;;
        *) fail "unexpected public-IP request: $url" ;;
    esac
}

PRIMARY_BODY='<html>Access denied</html>'
SECONDARY_BODY=$'198.51.100.7\r\n'
[[ "$(get_public_ipv4)" == 198.51.100.7 ]] || fail 'HTML response prevented IPv4 fallback'
[[ "$(wc -l < "$tmp_dir/requests")" -eq 2 ]] || fail 'fallback source was not queried'

: > "$tmp_dir/requests"
PRIMARY_BODY='198.51.100.8'
[[ "$(get_public_ipv4)" == 198.51.100.8 ]] || fail 'valid primary IPv4 changed'
[[ "$(wc -l < "$tmp_dir/requests")" -eq 1 ]] || fail 'valid primary still queried fallback'

PRIMARY_BODY='198.51.100.9'; PRIMARY_STATUS=22
[[ "$(get_public_ipv4)" == 198.51.100.7 ]] || fail 'HTTP-error body was accepted as an address'
PRIMARY_STATUS=0

PRIMARY_BODY='2001:db8::1'; SECONDARY_BODY='198.51.100.10'
[[ "$(get_public_ipv4)" == 198.51.100.10 ]] || fail 'IPv6 response accepted for IPv4 query'
PRIMARY_BODY='198.51.100.11'; SECONDARY_BODY=$'2001:db8::2\r\n'
[[ "$(get_public_ipv6)" == '[2001:db8::2]' ]] || fail 'IPv6 fallback or URL brackets are incorrect'

PRIMARY_BODY=$'198.51.\n100.12'; SECONDARY_BODY='999.1.1.1'
if output=$(get_public_ipv4); then fail 'malformed source bodies were accepted'; fi
[[ -z "$output" ]] || fail 'failed query leaked a malformed node address'
PRIMARY_BODY='[2001:db8::3]'; SECONDARY_BODY='2001:::3'
if output=$(get_public_ipv6); then fail 'malformed IPv6 source bodies were accepted'; fi
[[ -z "$output" ]] || fail 'failed IPv6 query leaked a malformed node address'

# The legacy chooser keeps its IPv6 preference and bracket format, with a
# checked IPv4 fallback when IPv6 is absent. No system file is changed.
get_public_ipv4() { printf '%s\n' '198.51.100.20'; }
get_public_ipv6() { [ "$HAVE_IPV6" = 1 ] && printf '%s\n' '[2001:db8::20]'; }
curl() { printf '%s\n' 'Example Transit'; }
grep() {
    if [[ " $* " == *' /etc/gai.conf '* ]]; then return 1; fi
    command grep "$@"
}
HAVE_IPV6=1
[[ "$(get_realip)" == '[2001:db8::20]' ]] || fail 'legacy IPv6 preference changed'
HAVE_IPV6=0
[[ "$(get_realip)" == '198.51.100.20' ]] || fail 'legacy IPv4 fallback failed'
printf '%s\n' 'Public IP response validation and fallback tests passed.'
