#!/usr/bin/env bash
# secret: get, set, rm and list over secret-tool with the attributes service ultron and name NAME; get exits 1 when
# there is none; list never prints a secret. secret-tool is a stub that keeps items as files.
set -euo pipefail
cd "$(dirname "$0")/.."
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
export T=$t HOME=$t/home XDG_RUNTIME_DIR=$t/run ULTRON_ROOT=$PWD PATH="$t/bin:$PATH"
mkdir -p "$t/bin" "$t/store" "$HOME"
fail() {
  echo "FAIL secret: $*"
  exit 1
}
# The stub: attributes must be exactly `service ultron name NAME`; search prints the format secret-tool does.
cat >"$t/bin/secret-tool" <<'EOF'
#!/usr/bin/env bash
cmd=$1
shift
if [[ $cmd == store ]]; then [[ $1 == --label ]] || exit 9; shift 2; fi
if [[ $cmd == search ]]; then [[ $1 == --all ]] || exit 9; shift; fi
[[ $1 == service && $2 == ultron ]] || exit 9
f="$T/store/${4//\//%}"
case $cmd in
store) [[ $3 == name ]] || exit 9; cat >"$f" ;;
lookup) [[ -f $f ]] || exit 1; cat "$f" ;;
clear) rm -f "$f" ;;
search)
  for f in "$T"/store/*; do
    [[ -f $f ]] || continue
    n=${f##*/}
    printf '[/org/freedesktop/secrets/collection/login/1]\nlabel = ultron: %s\nsecret = %s\n' "${n//%//}" "$(<"$f")"
    printf 'attribute.service = ultron\nattribute.name = %s\n' "${n//%//}" >&2
  done ;;
esac
EOF
chmod +x "$t/bin/secret-tool"
u() { bin/ultron secret "$@"; }

u get jocasta/jira-token && fail "get of a missing secret succeeded"
printf 'tok-1\n' | u set jocasta/jira-token
[[ $(<"$t/store/jocasta%jira-token") == tok-1 ]] || fail "set kept '$(<"$t/store/jocasta%jira-token")', want tok-1 without the newline"
[[ $(u get jocasta/jira-token) == tok-1 ]] || fail "get after set"
printf 'pw' | u set jocasta/gmail-app-password
[[ $(u list) == $'jocasta/gmail-app-password\njocasta/jira-token' ]] || fail "list: $(u list)"
u list | grep -q tok-1 && fail "list printed a secret"
u rm jocasta/jira-token
u get jocasta/jira-token && fail "get after rm succeeded"
printf '' | u set empty 2>/dev/null && fail "an empty secret was stored"
u get 'bad name' 2>/dev/null && fail "a name with a space was taken"
echo "secret ok"
