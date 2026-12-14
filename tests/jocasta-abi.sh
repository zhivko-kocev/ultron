#!/usr/bin/env bash
# jocasta-abi: ultron reads Jocasta's formats the way Jocasta writes them. lib/jocasta-abi.sh's jq programs run over
# Jocasta's own samples ($JOCASTA_ABI_SAMPLES in Jocasta's CI, else tests/fixtures/jocasta-abi/, copied by
# tests/update-jocasta-abi), attentiond turns the sample notifications into requests, and the device file and
# palette ultron writes have the sample's shape. A renamed or missing field fails here.
# shellcheck disable=SC2016 # stub bodies and jq programs: their $ must stay unexpanded.
set -euo pipefail
export LC_ALL=C.UTF-8
cd "$(dirname "$0")/.."
s=${JOCASTA_ABI_SAMPLES:-$PWD/tests/fixtures/jocasta-abi}
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
export T=$t HOME=$t/home XDG_RUNTIME_DIR=$t/run ULTRON_ROOT=$PWD PATH="$t/bin:$PATH" ULTRON_SWAPS=$t/swaps
unset SWAYSOCK ULTRON_TAG JOCASTA_THREAD
R=$XDG_RUNTIME_DIR/ultron
mkdir -p "$t/bin" "$HOME/.jocasta/agent" "$R"
fail() {
  echo "FAIL jocasta-abi: $*"
  exit 1
}
for f in notifications.jsonl status.json palette.json platform.json; do
  [[ -s "$s/$f" ]] || fail "no $f in $s (tests/update-jocasta-abi JOCASTA_CHECKOUT)"
done
# shellcheck source=../lib/common.sh
source lib/common.sh
# shellcheck source=../lib/jocasta-abi.sh
source lib/jocasta-abi.sh

# notifications.jsonl: every line is version 1 with the fields attentiond reads, and its class follows its reason.
n=0
while IFS= read -r line; do
  n=$((n + 1))
  jq -e '.v == 1 and has("paneId") and (.title | type == "string") and (.result | type == "string") and
    (. as $l | {blocked: ["approve", "question"], done: ["done"], failed: ["done"], event: ["info"], phase: ["info"]}
      | .[$l.reason] // [] | any(. == $l.class))' <<<"$line" >/dev/null ||
    fail "notifications.jsonl line $n: $line"
  mapfile -t f < <(jabi_notification "$line")
  ((${#f[@]} == 5)) || fail "line $n reads as ${#f[@]} fields, not 5: $line"
done <"$s/notifications.jsonl"
((n > 0)) || fail "notifications.jsonl is empty"

# status.json: schema 1, the counts the bar shows and the project in front that notes go to.
mapfile -t f < <(jabi_status "$(<"$s/status.json")")
[[ ${f[0]-} == 1 ]] || fail "status.json's schema is '${f[0]-}', not 1"
jq -e 'has("needsYou") and has("underway") and (.needsYou | type == "number") and (.underway | type == "number")' \
  "$s/status.json" >/dev/null || fail "status.json lacks the numbers needsYou and underway"
front=$(jq -r '.front.project' "$s/status.json")
[[ -n ${f[3]-} && ${f[3]} == "$front" ]] || fail "status.json's front project reads as '${f[3]-}', not '$front'"
mapfile -t f < <(jabi_status "$(jq -c '.front = {project: null, thread: null}' "$s/status.json")")
[[ -z ${f[3]-} ]] || fail "a front with a null project reads as '${f[3]}'"
# The bar's usage (Jocasta's 0773): whole dollars spent, the day's budget and the 5h window's percent, "" when absent.
mapfile -t f < <(jabi_status "$(<"$s/status.json")")
((${#f[@]} == 7)) || fail "status.json reads as ${#f[@]} lines, not 7"
[[ "${f[4]} ${f[5]} ${f[6]}" == "4 40 42" ]] ||
  fail "spend, budget and quota of the sample (4.5, 40, 0.42) read as '${f[4]} ${f[5]} ${f[6]}', not '4 40 42'"
mapfile -t f < <(jabi_status "$(jq -c '.budgetDay = null | .quota = []' "$s/status.json")")
[[ -z ${f[5]-} && -z ${f[6]-} && ${#f[@]} == 7 ]] || fail "no budget and no quota read as '${f[5]-}' '${f[6]-}'"

# palette.json: Jocasta's sample and the one ultron writes both read as a palette.
jabi_palette_ok "$s/palette.json" || fail "Jocasta's palette sample doesn't read as a palette"
# shellcheck source=../lib/cmd/apply.sh
source lib/cmd/apply.sh
theme_load nord
_apply_palette Mono
jabi_palette_ok "$HOME/.jocasta/agent/palette.json" || fail "the palette ultron writes doesn't read as one"

# platform.json: version 1; ultron writes only the sample's devices, each with the sample's keys.
[[ $(jabi_platform_version "$s/platform.json") == 1 ]] || fail "platform.json's sample isn't version 1"
for c in bwrap systemd-run secret-tool; do printf '#!/bin/sh\n' >"$t/bin/$c" && chmod +x "$t/bin/$c"; done
printf 'Filename Type Size Used Priority\n/dev/zram0 partition 1 0 100\n' >"$ULTRON_SWAPS"
NTFY_ENV=$t/ntfy.env
printf 'NTFY_URL=http://127.0.0.1:2586\nNTFY_TOKEN=tk_x\n' >"$NTFY_ENV"
conf_set LOCAL_AI yes
_apply_platform
mine=$HOME/.jocasta/agent/platform.json
[[ $(jabi_platform_version "$mine") == 1 ]] || fail "ultron's device file isn't version 1"
jq -e --slurpfile want "$s/platform.json" '(keys - ($want[0] | keys)) == [] and
  (.devices | to_entries | all(.key as $k | ($want[0].devices[$k] // null) as $w
    | $w != null and (.value | keys) == ($w | keys)))' "$mine" >/dev/null ||
  fail "ultron's device file differs in shape from Jocasta's sample: $(<"$mine")"

# attentiond over the sample notifications: blocked lines become requests for the boss window with their class
# and pane; a repeat raises nothing; a phase line goes to the phone.
stub() {
  printf '#!/usr/bin/env bash\n%s\n' "$2" >"$t/bin/$1"
  chmod +x "$t/bin/$1"
}
stub swaymsg 'if [[ $1 == -t ]]; then cat "$T/tree.json"; else echo "$*" >>"$T/sway.log"; fi'
stub setsid '[[ $1 == -f ]] && shift; echo "$*" >>"$T/setsid.log"'
stub notify-send ':'
stub pgrep 'exit 1'
stub makoctl ':'
jq -n '{id: 1, type: "root", nodes: [{id: 2, type: "output", nodes: [{id: 3, type: "workspace", name: "1:boss",
  nodes: [{id: 10, type: "con", app_id: "ultron-boss", name: "boss", pid: 900001, focused: false, nodes: []}]}]}]}' >"$t/tree.json"
touch "$R/focus" "$t/setsid.log"
log=$t/notifications.jsonl
: >"$log"
timeout 20 bash -c 'source lib/common.sh; source lib/cmd/attentiond.sh; _attn_jocasta_log "$1"' _ "$log" &
tailer=$!
sleep 0.5
# until_line FILE LINE: wait until line LINE of FILE has the text it should.
until_lines() {
  for ((i = 0; i < 50; i++)); do
    if [[ $(sed -n "$2" "$1" 2>/dev/null) == "$3" ]]; then return 0; fi
    sleep 0.1
  done
  kill "$tailer" 2>/dev/null || true
  fail "$4: $(cat "$1" 2>/dev/null)"
}
jq -c 'select(.reason == "blocked" and .class == "approve" and .paneId != null)' "$s/notifications.jsonl" | head -n1 >>"$log"
want=$(jq -r 'select(.reason == "blocked" and .class == "approve" and .paneId != null) | "\(.title)\napprove\n\(.paneId)"' \
  "$s/notifications.jsonl" | head -n3)
until_lines "$R/attention/10" '2p;5,6p' "$want" "an approve line's request"
jq -c 'select(.reason == "blocked" and .class == "question")' "$s/notifications.jsonl" | head -n1 >>"$log"
want=$(jq -r 'select(.reason == "blocked" and .class == "question") | "\(.title)\nquestion\n\(.paneId // "")"' \
  "$s/notifications.jsonl" | head -n3)
until_lines "$R/attention/10" '2p;5,6p' "$want" "a question line's request"
jq -c 'select(.reason == "phase")' "$s/notifications.jsonl" | head -n1 >>"$log"
for ((i = 0; i < 50; i++)); do
  if grep -q 'notify --phone-only' "$t/setsid.log"; then break; fi
  sleep 0.1
done
kill "$tailer" 2>/dev/null || true
wait "$tailer" 2>/dev/null || true
grep -q 'notify --phone-only' "$t/setsid.log" || fail "a phase line didn't go to the phone"

# ultron doctor: a running Jocasta whose status has schema 1 passes; one without a schema (older than 0.3) or with
# another schema fails.
stub jocasta 'cat "$T/status-now.json"'
# shellcheck source=../lib/cmd/doctor.sh
source lib/cmd/doctor.sh
# doctor_says STATUS WANT: _check_jocasta_abi's status line for STATUS starts with WANT.
doctor_says() {
  local got
  printf '%s\n' "$1" >"$t/status-now.json"
  got=$(_check_jocasta_abi | grep "status --json")
  [[ $got == "$2"* ]] || fail "doctor on status $1 says: $got"
}
doctor_says "$(<"$s/status.json")" PASS
doctor_says "$(jq -c 'del(.schema)' "$s/status.json")" FAIL
doctor_says "$(jq -c '.schema = 2' "$s/status.json")" FAIL
echo "jocasta-abi ok"
