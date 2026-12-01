# shellcheck shell=bash
# ultron secret get|set|rm NAME | list: tokens for agents' tools (Jocasta's calendar, mail and Jira, say) kept in your
# login keyring, unlocked at login, instead of in a file or a process environment. Over secret-tool, attributes
# `service ultron` and `name NAME`.
#   get NAME   print the secret (no newline); exit 1 when there is none
#   set NAME   store what comes on stdin (one trailing newline dropped); asks for it when stdin is a terminal
#   rm NAME    forget it
#   list       the names, one per line (never the secrets)

_SECRET_USAGE="usage: ultron secret get NAME | set NAME | rm NAME | list"

cmd_secret() {
  local verb=${1:-} name=${2:-} value
  case $verb in
  get | set | rm)
    [[ "$name" =~ ^[A-Za-z0-9][A-Za-z0-9._/-]*$ ]] || die "$_SECRET_USAGE (a NAME is letters, digits and . _ / -)"
    ;;
  list) ;;
  *) die "$_SECRET_USAGE" ;;
  esac
  have secret-tool || die "secret-tool isn't installed (package libsecret): ultron install packages"
  case $verb in
  get) secret-tool lookup service ultron name "$name" 2>/dev/null ;;
  set)
    if [[ -t 0 ]]; then
      read -rsp "Secret for $name (not shown): " value
      echo >&2
    else
      value=$(cat)
    fi
    [[ -n "$value" ]] || die "nothing to store for $name: pipe the secret in (printf %s TOKEN | ultron secret set $name)"
    printf '%s' "$value" | secret-tool store --label "ultron: $name" service ultron name "$name" ||
      die "the keyring refused $name (is it unlocked? log out and in, or open Passwords and Keys)"
    ;;
  rm) secret-tool clear service ultron name "$name" ;;
  list)
    # search prints each item's secret too: only the name attributes pass.
    { secret-tool search --all service ultron 2>&1 || true; } | sed -n 's/^attribute\.name = //p' | sort -u
    ;;
  esac
}
