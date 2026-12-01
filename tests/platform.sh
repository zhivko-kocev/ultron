#!/usr/bin/env bash
# The device file: `ultron apply` writes ~/.jocasta/agent/platform.json (version 1, platform ultron) with only the
# devices this machine has, and leaves an unchanged file alone; `ultron info --json` says where the user is.
set -euo pipefail
cd "$(dirname "$0")/.."
export HOME
HOME=$(mktemp -d)
trap 'rm -rf "$HOME"' EXIT
export ULTRON_ROOT=$PWD XDG_RUNTIME_DIR=$HOME/run ULTRON_SWAPS=$HOME/swaps ULTRON_SYS_DRM=$HOME/drm
# shellcheck source=../lib/common.sh
source lib/common.sh
# shellcheck source=../lib/cmd/apply.sh
source lib/cmd/apply.sh
fail() {
  echo "FAIL platform: $*"
  exit 1
}
NTFY_ENV=$HOME/ntfy.env
ensure_rundir
mkdir -p "$HOME/bin" "$HOME/drm"
# Only the stubs in $HOME/bin and the basic tools: bwrap and systemd-run exist only when stubbed.
for c in jq git tail grep cmp mktemp mv rm cat pgrep wc mkdir flock chmod touch stat date find sed awk head tr; do ln -s "$(type -P "$c")" "$HOME/bin/$c"; done
PATH=$HOME/bin
f=$HOME/.jocasta/agent/platform.json

_apply_platform
[[ ! -e "$f" ]] || fail "written without ~/.jocasta/agent"
mkdir -p "$HOME/.jocasta/agent"
conf_set LOCAL_AI no
printf 'Filename Type Size Used Priority\n' >"$ULTRON_SWAPS"
_apply_platform
jq -e --arg u "$PWD/bin/ultron" '.version == 1 and .platform == "ultron" and (.platformVersion | length > 0)
  and .devices == {presence: {command: [$u, "info", "--json"], field: "presence"},
    attention: {command: [$u, "attention", "--raise"], classes: ["approve", "question", "done", "info"]},
    bench: {command: [$u, "bench"]}}' "$f" >/dev/null ||
  fail "a bare machine has only presence, attention and bench: $(<"$f")"

for c in bwrap systemd-run secret-tool; do
  printf '#!/bin/sh\n' >"$HOME/bin/$c"
  chmod +x "$HOME/bin/$c"
done
printf 'Filename Type Size Used Priority\n/dev/zram0 partition 8388604 0 100\n' >"$ULTRON_SWAPS"
printf 'NTFY_URL=http://127.0.0.1:2586\nNTFY_TOKEN=tk_x\n' >"$NTFY_ENV"
conf_set LOCAL_AI yes
_apply_platform
jq -e --arg u "$PWD/bin/ultron" '.devices.cell == {tool: "bwrap"} and .devices.scope == {tool: "systemd-run"}
  and .devices.swap == {compressed: true} and .devices.localModel == {endpoint: "http://127.0.0.1:11434"}
  and .devices.phone == {command: [$u, "notify", "--phone-only"]} and .devices.secrets == {command: [$u, "secret"]}' "$f" >/dev/null ||
  fail "devices: $(<"$f")"
printf 'Filename Type Size Used Priority\n/swap/file file 8388604 0 -2\n' >"$ULTRON_SWAPS"
_apply_platform
jq -e '.devices.swap == {compressed: false}' "$f" >/dev/null || fail "a disk swap isn't compressed: $(<"$f")"

touch -d '2001-01-01' "$f"
_apply_platform
[[ $(stat -c %Y "$f") == "$(date -d 2001-01-01 +%s)" ]] || fail "an unchanged device file was written again"
[[ -z $(find "$HOME/.jocasta/agent" -name '.platform.json.*') ]] || fail "a temporary file was left"

# Presence: here, focus (focus mode), away.
PATH=$HOME/bin:/usr/bin:/bin
[[ $(presence) == here ]] || fail "presence isn't here"
touch "$R/focus"
[[ $(presence) == focus ]] || fail "focus mode isn't focus"
touch "$R/away"
[[ $(presence) == away ]] || fail "away isn't away"
got=$(bin/ultron info --json | jq -r .presence)
[[ $got == away ]] || fail "ultron info --json presence is $got"
echo "platform ok"
