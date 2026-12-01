#!/usr/bin/env bash
# Snapshots before an agent's root: the agents' sudo puts /usr/lib/ultron/with-snapshot in front of a command run as
# root (after sudo's own options), never in front of a root shell, a file edit, another user or sudo's own requests,
# and not with SNAPSHOT_AGENT_ROOT=0. with-snapshot takes a numbered snapshot described "agent: <60 characters>",
# then runs the command, also when snapper fails. Copies run with sudo, snapper and the helper path pointed at stubs.
set -euo pipefail
cd "$(dirname "$0")/.."
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
export T=$t HOME=$t/home
mkdir -p "$t/bin" "$HOME/.config/ultron/conf.d"
fail() {
  echo "FAIL snapshot: $*"
  exit 1
}
cat >"$t/bin/sudo" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$@" >"$T/sudo.argv"
EOF
cat >"$t/bin/snapper" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$@" >"$T/snapper.argv"
exit "${SNAPPER_EXIT:-0}"
EOF
touch "$t/snapper-config"
chmod +x "$t/bin/sudo" "$t/bin/snapper"
helper=$t/with-snapshot
sed -e "s#/usr/bin/sudo#$t/bin/sudo#g" -e "s#/usr/lib/ultron/with-snapshot#$helper#" \
  home/agentbin/.local/lib/ultron/agent-bin/sudo >"$t/agent-sudo"
sed -e "s#/usr/bin/snapper#$t/bin/snapper#g" -e "s#/etc/snapper/configs/root#$t/snapper-config#" \
  system/usr/lib/ultron/with-snapshot >"$helper"
chmod +x "$helper"
if ! grep -q "$t/bin/sudo" "$t/agent-sudo" || ! grep -q "$t/bin/snapper" "$helper"; then
  fail "the sudo or snapper path moved; update tests/snapshot.sh"
fi

# argv ARGS...: what the agents' sudo hands to sudo, one per line.
argv() {
  bash "$t/agent-sudo" "$@"
  cat "$t/sudo.argv"
}
lines() { printf '%s\n' "$@"; }
[[ $(argv pacman -S foo) == $(lines -k -A "$helper" pacman -S foo) ]] || fail "a root command: $(argv pacman -S foo)"
[[ $(argv -E -D /tmp systemctl restart x) == $(lines -k -A -E -D /tmp "$helper" systemctl restart x) ]] ||
  fail "options then a command: $(argv -E -D /tmp systemctl restart x)"
[[ $(argv -- ls /root) == $(lines -k -A -- "$helper" ls /root) ]] || fail "after --: $(argv -- ls /root)"
for plain in "-s" "-i" "-e /etc/fstab" "-v" "-l" "-u nobody id" "-uroot id" "--user=root id" "-g wheel id" "-K"; do
  # shellcheck disable=SC2086 # each case is several words on purpose
  [[ $(argv $plain) == $(lines -k -A $plain) ]] || fail "sudo $plain got the snapshot: $(argv $plain)"
done
echo 'SNAPSHOT_AGENT_ROOT=0' >"$HOME/.config/ultron/conf.d/x.conf"
[[ $(argv true) == $(lines -k -A true) ]] || fail "SNAPSHOT_AGENT_ROOT=0 in conf.d still snapshots"
echo 'SNAPSHOT_AGENT_ROOT="1"' >"$HOME/.config/ultron/ultron.conf"
[[ $(argv true) == $(lines -k -A "$helper" true) ]] || fail "ultron.conf doesn't win over conf.d"

# with-snapshot: the snapshot, then the command (its exit status is the command's).
long=$(printf 'x%.0s' {1..80})
out=$("$helper" echo "$long")
[[ $out == "$long" ]] || fail "the command didn't run: $out"
[[ $(<"$t/snapper.argv") == $(lines -c root create -c number -d "agent: echo ${long:0:55}") ]] ||
  fail "snapper got: $(<"$t/snapper.argv")"
"$helper" sh -c 'exit 7' && fail "the command's exit status was lost"
[[ $(SNAPPER_EXIT=1 "$helper" echo ran 2>/dev/null) == ran ]] || fail "a failed snapshot stopped the command"
echo "snapshot ok"
