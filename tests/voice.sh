#!/usr/bin/env bash
# voice: omp's dictation key (app.stt.toggle in keybindings.yml) becomes wtype's arguments; Super+V goes to the boss
# and presses it; no binding is an error that says what to run. sway and wtype are stubs.
# shellcheck disable=SC2016 # stub bodies are scripts of their own: their $ must reach the file unexpanded.
set -euo pipefail
cd "$(dirname "$0")/.."
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
export T=$t HOME=$t/home XDG_RUNTIME_DIR=$t/run ULTRON_ROOT=$PWD PATH="$t/bin:$PATH"
unset PI_CODING_AGENT_DIR SWAYSOCK
mkdir -p "$t/bin" "$HOME/.omp/agent" "$HOME/.config/ultron"
fail() {
  echo "FAIL voice: $*"
  exit 1
}
stub() {
  printf '#!/usr/bin/env bash\n%s\n' "$2" >"$t/bin/$1"
  chmod +x "$t/bin/$1"
}
stub swaymsg 'if [[ $1 == -t ]]; then cat "$T/tree.json"; else echo "$*" >>"$T/sway.log"; fi'
stub wtype 'echo "$*" >>"$T/wtype.log"'
stub omp ':'
jq -n '{id: 1, type: "root", nodes: [{id: 2, type: "output", nodes: [{id: 3, type: "workspace", name: "1:boss",
  nodes: [{id: 10, type: "con", app_id: "ultron-boss", name: "boss", pid: 900001, focused: false, nodes: []}]}]}]}' >"$t/tree.json"
echo 'BOSS=omp' >"$HOME/.config/ultron/ultron.conf"
k=$HOME/.omp/agent/keybindings.yml

# chord VALUE: wtype's arguments for app.stt.toggle: VALUE, on one line.
chord() {
  printf '# omp keys\napp.live.toggle: []\napp.stt.toggle: %s\n' "$1" >"$k"
  bash -c 'source lib/common.sh; source lib/cmd/voice.sh; voice_chord "$1" | paste -sd" "' _ "$k"
}
[[ $(chord f9) == '-k F9' ]] || fail "f9: $(chord f9)"
[[ $(chord '"ctrl+shift+v"') == '-M ctrl -M shift -k v -m ctrl -m shift' ]] || fail "ctrl+shift+v: $(chord '"ctrl+shift+v"')"
[[ $(chord '[alt+enter, f2]') == '-M alt -k Return -m alt' ]] || fail "a list: $(chord '[alt+enter, f2]')"
[[ -z $(chord '[]') ]] || fail "an empty binding gave a chord"

chord f9 >/dev/null
touch "$t/sway.log" "$t/wtype.log"
bin/ultron voice
grep -qxF '[con_id=10] focus' "$t/sway.log" || fail "voice didn't go to the boss: $(<"$t/sway.log")"
grep -qxF -- '-k F9' "$t/wtype.log" || fail "voice didn't press F9: $(<"$t/wtype.log")"
chord '[]' >/dev/null
out=$(bin/ultron voice 2>&1) && fail "voice ran with no dictation key"
[[ $out == *"jocasta setup"* ]] || fail "no dictation key: $out"
echo "voice ok"
