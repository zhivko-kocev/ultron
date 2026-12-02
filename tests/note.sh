#!/usr/bin/env bash
# note: with a project in Jocasta's front the note goes to `jocasta note <project> <text>`; with none, no Jocasta or
# a refused note, it is a line in the friction notes file. fuzzel, sway and jocasta are stubs.
# shellcheck disable=SC2016 # stub bodies are scripts of their own: their $ must reach the file unexpanded.
set -euo pipefail
cd "$(dirname "$0")/.."
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
export T=$t HOME=$t/home XDG_RUNTIME_DIR=$t/run ULTRON_ROOT=$PWD PATH="$t/bin:$PATH"
mkdir -p "$t/bin" "$HOME"
fail() {
  echo "FAIL note: $*"
  exit 1
}
stub() {
  printf '#!/usr/bin/env bash\n%s\n' "$2" >"$t/bin/$1"
  chmod +x "$t/bin/$1"
}
stub swaymsg 'echo "{\"focused\": true, \"name\": \"editor\"}"'
stub fuzzel 'echo "$*" >>"$T/fuzzel.log"; echo "retry the upload"'
stub notify-send ':'
stub jocasta 'case $1 in
status) [[ -s $T/status.json ]] || exit 3; cat "$T/status.json" ;;
note) echo "$2|$3" >>"$T/jocasta.log"; exit "${NOTE_EXIT:-0}" ;;
esac'
notes=$HOME/.local/share/ultron/jocasta-notes.md
# wait_for FILE: the background note has landed.
wait_for() {
  for ((i = 0; i < 50; i++)); do
    if [[ -s $1 ]]; then return 0; fi
    sleep 0.1
  done
  fail "nothing reached $1"
}

# Jocasta's own status sample (tests/fixtures/jocasta-abi/), whose front project is acme.
cp tests/fixtures/jocasta-abi/status.json "$t/status.json"
bin/ultron note jocasta
wait_for "$t/jocasta.log"
[[ $(<"$t/jocasta.log") == 'acme|retry the upload' ]] || fail "jocasta note got: $(<"$t/jocasta.log")"
grep -q 'Note for acme' "$t/fuzzel.log" || fail "the prompt doesn't name the project"
[[ ! -e $notes ]] || fail "a note Jocasta took also went to the file"

NOTE_EXIT=1 bin/ultron note jocasta
wait_for "$notes"
grep -q '\[editor\] retry the upload$' "$notes" || fail "a refused note isn't in the file: $(<"$notes")"

rm -f "$notes"
jq '.front = {project: null, thread: null}' tests/fixtures/jocasta-abi/status.json >"$t/status.json"
bin/ultron note jocasta
grep -q '\[editor\] retry the upload$' "$notes" || fail "with nothing in front the note isn't in the file"
rm -f "$notes" "$t/status.json"
bin/ultron note jocasta
grep -q 'retry the upload$' "$notes" || fail "with Jocasta down the note isn't in the file"
echo "note ok"
