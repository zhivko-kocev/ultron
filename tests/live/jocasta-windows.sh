#!/usr/bin/env bash
# tests/live/jocasta-windows.sh REVIEW_ID BRIEF_ID [OUT]: Jocasta's windows land where ultron's sway rules put them,
# without taking focus. Run INSIDE the test VM (vm/ultron-vm ssh), never on your own desktop and never from tests/run:
# it starts its own headless sway with ultron's config, so no screen is needed.
#   REVIEW_ID, BRIEF_ID  a review page and a morning brief that `jocasta view` can open in the running Jocasta
#                        (JOCASTA_DATA_DIR may point it at a sandbox holding them)
#   OUT                  where the screenshots go (default ./jocasta-windows-shots)
# Checks, from swaymsg -t get_tree: app ids jocasta-review, jocasta-show (jocasta brief open of the brief-spec sample)
# and jocasta-brief on workspace 2, jocasta-board on 4, and the focused workspace unchanged. Prints
# "jocasta-windows ok" or the first FAIL.
set -euo pipefail
cd "$(dirname "$0")/../.."
review=${1:?usage: tests/live/jocasta-windows.sh REVIEW_ID BRIEF_ID [OUT]}
brief=${2:?usage: tests/live/jocasta-windows.sh REVIEW_ID BRIEF_ID [OUT]}
out=$(realpath -m "${3:-jocasta-windows-shots}")
spec=$PWD/tests/fixtures/jocasta-abi/brief-spec.json
fail() {
  echo "FAIL jocasta-windows: $*"
  exit 1
}
for c in sway swaymsg grim jocasta jq; do
  command -v "$c" >/dev/null || fail "$c isn't installed here (run this in the VM ultron installed)"
done
[[ -s $spec ]] || fail "no brief spec at $spec"
mkdir -p "$out"

# A headless sway of our own with ultron's config; its IPC socket is the newest one it creates.
export XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}
log=$(mktemp)
WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 sway -c "$HOME/.config/sway/config" >"$log" 2>&1 &
sway_pid=$!
pids=()
cleanup() {
  for p in "${pids[@]}"; do kill "$p" 2>/dev/null || true; done
  swaymsg exit >/dev/null 2>&1 || kill "$sway_pid" 2>/dev/null || true
  rm -f "$log"
}
trap cleanup EXIT
export SWAYSOCK=""
for ((i = 0; i < 100; i++)); do
  SWAYSOCK=$(compgen -G "$XDG_RUNTIME_DIR/sway-ipc.$(id -u).$sway_pid.sock" || true)
  if [[ -n $SWAYSOCK ]] && swaymsg -t get_version >/dev/null 2>&1; then break; fi
  sleep 0.1
done
[[ -n $SWAYSOCK ]] || fail "headless sway didn't start: $(tail -n5 "$log")"
export WAYLAND_DISPLAY
WAYLAND_DISPLAY=$(compgen -G "$XDG_RUNTIME_DIR/wayland-*" | grep -v '\.lock$' | tail -n1)
WAYLAND_DISPLAY=${WAYLAND_DISPLAY##*/}

# The user is on workspace 6; nothing Jocasta opens may move them.
swaymsg 'workspace "6:term"' >/dev/null
focused() { swaymsg -t get_workspaces | jq -r '.[] | select(.focused) | .name'; }
before=$(focused)

jocasta board >/dev/null 2>&1 &
pids+=($!)
jocasta brief open "$spec" >/dev/null 2>&1 &
pids+=($!)
jocasta view "$review" >/dev/null 2>&1 &
pids+=($!)
jocasta view "$brief" >/dev/null 2>&1 &
pids+=($!)

# ws_of APP_ID: the workspace holding a window with that app id ("" while there is none).
ws_of() {
  swaymsg -t get_tree | jq -r --arg a "$1" 'first(.. | objects | select(.type? == "workspace") | .name as $w
    | .. | objects | select(.app_id? == $a) | $w) // ""'
}
for want in jocasta-review:2 jocasta-show:2 jocasta-brief:2 jocasta-board:4; do
  app=${want%:*} n=${want#*:} ws=""
  for ((i = 0; i < 200; i++)); do
    ws=$(ws_of "$app")
    if [[ -n $ws ]]; then break; fi
    sleep 0.1
  done
  [[ -n $ws ]] || fail "no $app window within 20 s"
  [[ ${ws%%:*} == "$n" ]] || fail "$app is on workspace $ws, not $n"
done
[[ $(focused) == "$before" ]] || fail "a Jocasta window moved you from $before to $(focused)"

# Shots of 2 and 4 (moving there now that the checks are done).
for n in 2 4; do
  name=$(swaymsg -t get_workspaces | jq -r --arg n "$n" '.[] | select(.name | startswith($n + ":")) | .name')
  swaymsg "workspace \"$name\"" >/dev/null
  sleep 0.5
  grim "$out/workspace-$n.png"
done
echo "shots in $out"
echo "jocasta-windows ok"
