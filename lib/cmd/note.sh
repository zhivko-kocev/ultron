# shellcheck shell=bash
# ultron note jocasta (Super+Shift+J): note something wherever you are. When Jocasta runs and has a project in front
# (`front.project` of `jocasta status --json`), the note goes to that project with `jocasta note <project> <text>`
# (Jocasta asks your Allow in its terminal); else, or when Jocasta refuses it, it is a Jocasta friction note for the
# improvement loop, in $JOCASTA_NOTES.

# shellcheck source=../jocasta-abi.sh
source "$ULTRON_ROOT/lib/jocasta-abi.sh"

# _note_file TITLE TEXT: one friction note line in $JOCASTA_NOTES.
_note_file() {
  mkdir -p "${JOCASTA_NOTES%/*}"
  printf -- '- %s [%s] %s\n' "$(date -Iseconds)" "$1" "$2" >>"$JOCASTA_NOTES"
}

# _note_front: the project Jocasta has in front, empty when Jocasta doesn't answer or has none.
_note_front() {
  local out f=()
  out=$(timeout 2 jocasta status --json 2>/dev/null) || return 0
  mapfile -t f < <(jabi_status "$out")
  printf '%s\n' "${f[3]-}"
}

cmd_note() {
  [[ ${1:-} == jocasta ]] || die "usage: ultron note jocasta"
  local title text front="" prompt="Jocasta note ▸ "
  title=$(focused_title 2>/dev/null || true)
  if have jocasta; then front=$(_note_front); fi
  if [[ -n "$front" ]]; then prompt="Note for $front ▸ "; fi
  text=$(fuzzel --dmenu --lines 0 --prompt "$prompt" </dev/null) || return 0
  [[ -n "$text" ]] || return 0
  if [[ -n "$front" ]]; then
    # In the background: Jocasta waits for your Allow. A refused or failed note is kept in the notes file.
    {
      if ! jocasta note "$front" "$text" >/dev/null 2>&1; then _note_file "$title" "$text"; fi
    } </dev/null &
    disown
    desktop_notify "Noted for $front" "$text (allow it in Jocasta)"
  else
    _note_file "$title" "$text"
    desktop_notify "Noted" "$text"
  fi
}
