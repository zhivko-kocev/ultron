#!/usr/bin/env bash
# tests/live/jocasta-windows.sh REVIEW_ID BRIEF_ID [OUT]: Jocasta's windows land where ultron's sway rules put them,
# without taking focus. Run INSIDE the test VM (vm/ultron-vm ssh), never on your own desktop and never from tests/run:
# it starts its own headless sway with ultron's config, so no screen is needed. That sway allocates its buffers on the
# VM's GPU: start the VM with `vm/ultron-vm run` or `run --headless-3d`, not `--headless` (no 3D: grim finds nothing).
#   REVIEW_ID, BRIEF_ID  a review page and a morning brief that `jocasta view` can open in the running Jocasta
#                        (JOCASTA_DATA_DIR may point it at a sandbox holding them)
#   OUT                  where the screenshots go (default ./jocasta-windows-shots)
# Checks, from swaymsg -t get_tree: app ids jocasta-review, jocasta-show (jocasta brief open of the brief-spec sample,
# less the sections a running Jocasta fills from a thread) and jocasta-brief on workspace 2, jocasta-board on 4, and
# the focused workspace unchanged. Each window's output goes to OUT/<app id>.log and shots of workspaces 2 and 4 to
# OUT. Prints every FAIL, else "jocasta-windows ok".
set -euo pipefail
cd "$(dirname "$0")/../.."
review=${1:?usage: tests/live/jocasta-windows.sh REVIEW_ID BRIEF_ID [OUT]}
brief=${2:?usage: tests/live/jocasta-windows.sh REVIEW_ID BRIEF_ID [OUT]}
out=$(realpath -m "${3:-jocasta-windows-shots}")
spec=$PWD/tests/fixtures/jocasta-abi/brief-spec.json
fails=0
fail() {
  echo "FAIL jocasta-windows: $*"
  exit 1
}
# miss TEXT: a failed check; the others still run.
miss() {
  echo "FAIL jocasta-windows: $*"
  fails=$((fails + 1))
}
for c in sway swaymsg grim jocasta jq; do
  command -v "$c" >/dev/null || fail "$c isn't installed here (run this in the VM ultron installed)"
done
[[ -s $spec ]] || fail "no brief spec at $spec"
mkdir -p "$out"
# A section with a `thread` is filled by a running Jocasta from that thread; the sandbox has none.
jq 'del(.sections[] | select(has("thread")))' "$spec" >"$out/brief-spec.json"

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

jocasta board >"$out/jocasta-board.log" 2>&1 &
pids+=($!)
jocasta brief open "$out/brief-spec.json" >"$out/jocasta-show.log" 2>&1 &
pids+=($!)
jocasta view "$review" >"$out/jocasta-review.log" 2>&1 &
pids+=($!)
jocasta view "$brief" >"$out/jocasta-brief.log" 2>&1 &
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
  if [[ -z $ws ]]; then
    miss "no $app window within 20 s (its output: $(tail -n3 "$out/$app.log" | tr '\n' ' '))"
  elif [[ ${ws%%:*} != "$n" ]]; then
    miss "$app is on workspace $ws, not $n"
  fi
done
if [[ $(focused) != "$before" ]]; then miss "a Jocasta window moved you from $before to $(focused)"; fi
swaymsg -t get_tree >"$out/tree.json"

# Shots of 2 and 4 (moving there now that the checks are done); a workspace with no window has none.
for n in 2 4; do
  name=$(swaymsg -t get_workspaces | jq -r --arg n "$n" 'first(.[] | select(.name | startswith($n + ":")) | .name) // ""')
  if [[ -z $name ]]; then continue; fi
  swaymsg "workspace \"$name\"" >/dev/null
  sleep 0.5
  grim "$out/workspace-$n.png"
done
echo "shots in $out"
((fails == 0)) || exit 1
echo "jocasta-windows ok"
