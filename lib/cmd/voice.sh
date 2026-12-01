# shellcheck shell=bash
# ultron voice (Super+V): start or stop dictation in the boss. It goes to the boss window (with Jocasta, its boss
# row) and sends omp's dictation key, `app.stt.toggle` in omp's keybindings.yml (Jocasta's setup writes F9 there),
# with wtype, as `ultron boss` sends its keys. omp records and transcribes on this PC.

# voice_chord FILE: the wtype arguments for app.stt.toggle in FILE (like f9, ctrl+shift+v), one per line; 1 when
# FILE doesn't bind it.
voice_chord() {
  local line val part key parts=() mods=() out=()
  line=$(grep -m1 -E '^[[:space:]]*app\.stt\.toggle[[:space:]]*:' "$1" 2>/dev/null) || return 1
  val=${line#*:}
  val=${val//[[:space:]\"\']/}
  val=${val#[}
  val=${val%]}
  val=${val%%,*}
  [[ -n "$val" ]] || return 1
  IFS=+ read -ra parts <<<"${val,,}"
  key=${parts[-1]}
  for part in "${parts[@]:0:${#parts[@]}-1}"; do
    case $part in
    ctrl | control) mods+=(ctrl) ;;
    alt) mods+=(alt) ;;
    shift) mods+=(shift) ;;
    super | meta | cmd) mods+=(logo) ;;
    *) return 1 ;;
    esac
  done
  case $key in
  f[1-9] | f1[0-9] | f2[0-4]) key=${key^^} ;;
  enter | return) key=Return ;;
  space) key=space ;;
  tab) key=Tab ;;
  escape | esc) key=Escape ;;
  backspace) key=BackSpace ;;
  ?) ;;
  *) return 1 ;;
  esac
  for part in "${mods[@]}"; do out+=(-M "$part"); done
  out+=(-k "$key")
  for part in "${mods[@]}"; do out+=(-m "$part"); done
  printf '%s\n' "${out[@]}"
}

cmd_voice() {
  (($# == 0)) || die "usage: ultron voice"
  local file=${PI_CODING_AGENT_DIR:-$HOME/.omp/agent}/keybindings.yml chord=()
  mapfile -t chord < <(voice_chord "$file" || true)
  ((${#chord[@]})) || die "omp has no dictation key (app.stt.toggle in $file): run jocasta setup, or bind one there"
  "$ULTRON_ROOT/bin/ultron" boss
  wtype "${chord[@]}"
}
