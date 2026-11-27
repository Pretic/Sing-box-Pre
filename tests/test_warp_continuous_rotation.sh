#!/usr/bin/env bash
set -euo pipefail
script="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/sing-box.sh"
source <(sed -n '/^rotate_warp_identity_until_new() {/,/^}/p' "$script")
fail() { echo "FAIL: $*" >&2; exit 1; }
red() { :; }; yellow() { :; }
warp_rotation_now() { printf '%s' "$MOCK_NOW"; }
sleep() {
    WAITS+=("$1"); MOCK_NOW=$((MOCK_NOW+$1))
    [[ "${CANCEL_WAIT:-0}" != 1 ]]
}
warp_rotation_wait() { sleep "$1" || return 130; }
rotate_warp_identity_once() {
    [[ "$1" == 4 ]] || fail 'requestedIPv4 not passed to attempt'
    local rc="${QUEUE[$CALLS]:-99}"
    CALLS=$((CALLS+1)); WARP_REGISTRATION_RETRY_AFTER=900
    return "$rc"
}
reset() { QUEUE=("$@"); CALLS=0; MOCK_NOW=0; WAITS=(); CANCEL_WAIT=0; unset WARP_ROTATION_MAX_BATCHES WARP_ROTATION_MAX_SECONDS; }
reset 6 0
rc=0; rotate_warp_identity_until_new || rc=$?
[[ "$rc" == 6 && "$CALLS" == 1 && "${#WAITS[@]}" == 0 ]] || fail 'default run did not stop promptly after one batch'
reset 6 6 6 6 6 0
WARP_ROTATION_MAX_BATCHES=0; WARP_ROTATION_MAX_SECONDS=0
rotate_warp_identity_until_new
[[ "$CALLS" == 6 && "${WAITS[*]}" == '30 60 120 240 300' ]] || fail 'explicit sustained mode or backoff missing'
reset 4 0
rc=0; rotate_warp_identity_until_new || rc=$?
[[ "$rc" == 4 && "$CALLS" == 1 && "${#WAITS[@]}" == 0 ]] || fail 'network failure retried registrations'
reset 7 0
rc=0; rotate_warp_identity_until_new || rc=$?
[[ "$rc" == 7 && "$CALLS" == 1 && "${#WAITS[@]}" == 0 ]] || fail 'rate-limit response did not stop registrations'
for terminal in 1 2 5 8 9 10 130 143; do
    reset "$terminal" 0; rc=0; rotate_warp_identity_until_new || rc=$?
    [[ "$rc" == "$terminal" && "$CALLS" == 1 && "${#WAITS[@]}" == 0 ]] || fail 'terminal result retried'
done
reset 6 6 0; WARP_ROTATION_MAX_BATCHES=2
rc=0; rotate_warp_identity_until_new || rc=$?
[[ "$rc" == 6 && "$CALLS" == 2 && "${WAITS[*]}" == 30 ]] || fail 'explicit batch budget ignored or final batch slept'
reset 6 6 0; WARP_ROTATION_MAX_SECONDS=20; WARP_ROTATION_MAX_BATCHES=0
rc=0; rotate_warp_identity_until_new || rc=$?
[[ "$rc" == 6 && "$CALLS" == 1 && "${#WAITS[@]}" == 0 ]] || fail 'cooldown exceeded duration budget'
reset 6 0; CANCEL_WAIT=1; WARP_ROTATION_MAX_BATCHES=0
rc=0; rotate_warp_identity_until_new || rc=$?
[[ "$rc" == 130 && "$CALLS" == 1 ]] || fail 'cancelled wait continued'
echo 'Bounded default rotation, explicit sustained mode, rate-limit exit, budgets and cancellation tests passed.'
