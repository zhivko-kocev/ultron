# shellcheck shell=bash
# ultron attentiond: the attention daemon (systemd --user). It follows sway: a focused window answers its
# attention request; reaching a workspace clears its "new" mark, drops requests of closed windows and closes
# tagged windows whose folder is gone; closing a shown window clears the mark of its workspace once no shown
# window is left there; an agent's visible browser window goes to workspace 3. When the boss is Jocasta it
# turns Jocasta's notifications into attention requests. Any watcher ending ends the service;
# systemd restarts it.

# shellcheck source=attention.sh
source "$ULTRON_ROOT/lib/cmd/attention.sh"
# shellcheck source=show.sh
source "$ULTRON_ROOT/lib/cmd/show.sh"

cmd_attentiond() {
  ensure_rundir
  local pids=() rc=0 log
  _attn_sway &
  pids+=($!)
  # The boss may become Jocasta later: its log is followed either way, and tail -F simply waits while the
  # file doesn't exist. Jocasta logs its questions there too (reason blocked).
  log="$(jocasta_data_dir)/notifications.jsonl"
  _attn_jocasta_log "$log" &
  pids+=($!)
  say "watching sway and $log"
  wait -n "${pids[@]}" || rc=$?
  kill "${pids[@]}" 2>/dev/null || true
  die "a watcher stopped (exit $rc)"
}

_attn_sway() {
  local kind a b
  # swaymsg may pretty-print each event over several lines; jq reads the stream either way.
  swaymsg -t subscribe -m '["workspace","window"]' |
    jq -r --unbuffered '
      if has("container") then
        if .change == "focus" then "focus\t\(.container.id)"
        elif .change == "new" then "new\t\(.container.id)\t\(.container.pid // 0)\t\(.container.app_id // "")"
        elif .change == "close" then "close\t\(.container.id)"
        else empty end
      elif .change == "focus" then "ws\t\(.current.name // "")"
      else empty end' |
    while IFS=$'\t' read -r kind a b c; do
      _attn_event "$kind" "$a" "${b:-}" "${c:-}" || true
    done
}

# _attn_event focus CON | ws NAME | new CON PID APP_ID | close CON
_attn_event() {
  case $1 in
  focus) attention_seen "$2" ;;
  ws) show_locked _attn_ws_focus "$2" ;;
  close) show_locked _attn_closed "$2" ;;
  new)
    if [[ "${4:-}" == jocasta-* ]]; then
      show_locked _attn_jocasta_window "$2" "$4"
    elif _attn_agent_browser "$3"; then
      show_locked _attn_agent_window "$2"
    fi
    ;;
  esac
}

# _attn_ws_focus NAME: the user is on workspace NAME.
_attn_ws_focus() {
  local alive f
  show_unmark "${1%%:*}"
  alive=$(sway_ids true 2>/dev/null) || return 0
  alive=" ${alive//$'\n'/ } "
  for f in "$_ATTN_DIR"/*; do
    [[ -f "$f" && "$alive" != *" ${f##*/} "* ]] || continue
    attention_seen "${f##*/}" gone
  done
  show_sweep "$alive"
}

# _attn_closed CON: a window closed. When `show` opened it, forget it, and clear the marks of workspaces 2-4 (where
# shown windows go) that no longer hold a shown window: sway's close event doesn't say where the window was.
_attn_closed() {
  local con=$1 tmp tree left="" ws c n
  [[ "$con" =~ ^[0-9]+$ && -s "$_SHOW_REG" ]] && grep -q "^$con"$'\t' "$_SHOW_REG" || return 0
  tmp=$(mktemp "$R/.shown.XXXXXX")
  grep -v "^$con"$'\t' "$_SHOW_REG" >"$tmp" || true
  mv "$tmp" "$_SHOW_REG"
  if [[ -s "$R/shown-last" && $(<"$R/shown-last") == "$con" ]]; then rm -f "$R/shown-last"; fi
  [[ -s "$R/new" ]] || return 0
  tree=$(swaymsg -t get_tree 2>/dev/null) || return 0
  local -A reg=()
  while IFS=$'\t' read -r c _; do reg[$c]=1; done <"$_SHOW_REG"
  while IFS=$'\t' read -r c ws; do
    if [[ -n "${reg[$c]-}" ]]; then left+=" ${ws%%:*}"; fi
  done < <(jq -r '
    .. | objects | select(.type? == "workspace") | .name as $ws
    | .. | objects | select(has("app_id") or has("window_properties")) | [.id, $ws] | @tsv' <<<"$tree")
  for n in 2 3 4; do
    if [[ "$left " != *" $n "* ]]; then show_unmark "$n"; fi
  done
}

# _attn_agent_browser PID: 0 when PID is a browser an agent drives (remote debugging on, not the preview profile).
_attn_agent_browser() {
  local pid=$1 args=()
  [[ "$pid" =~ ^[0-9]+$ ]] && ((pid > 1)) || return 1
  mapfile -d '' args 2>/dev/null <"/proc/$pid/cmdline" || return 1
  [[ "${args[*]}" == *--remote-debugging* && "${args[*]}" != *"$PREVIEW_PROFILE"* ]]
}

# _attn_agent_window CON: an agent's browser showed a window: it goes to workspace 3 like the windows `show` opens.
_attn_agent_window() {
  _show_move "$1" 3 || return 0
  show_reg_add "$1" "agent-web:$1" - -
  show_mark 3 "$1"
}

# _attn_jocasta_window CON APP_ID: one of Jocasta's windows (sway's assign rules placed it on 2 or 4): it is a
# shown window like the ones `show` opens, so the bar marks its workspace and Super+A can reach it.
_attn_jocasta_window() {
  local n=2
  if [[ "$2" == jocasta-board ]]; then n=4; fi
  show_reg_add "$1" "jocasta:$1" - -
  show_mark "$n" "$1"
}

# Jocasta writes one JSON line per notification: reason is blocked, done, failed, event or phase. A phase line
# (Jocasta 0.2 on) is a thread changing phase, its title one line like "acme-api/refunds: review · $1.84": it goes
# to the phone only, so the phone holds a running summary of the threads. From Jocasta 0.3 a line has "v": 1 and a
# class (approve, question, done, info): a blocked line's request keeps its class (question when it has none) and
# its pane as the thread.
_attn_jocasta_log() {
  local line reason title result class thread f
  tail -n0 -F "$1" 2>/dev/null | while IFS= read -r line; do
    mapfile -t f < <(jq -r '(.reason // ""), (.title // "" | gsub("[\n\t]"; " ")), (.result // ""),
      (if .class == "approve" then "approve" else "question" end), (.paneId // "" | tostring | gsub("[\n\t]"; " "))' <<<"$line" 2>/dev/null)
    ((${#f[@]} == 5)) || continue
    reason=${f[0]} title=${f[1]} result=${f[2]} class=${f[3]} thread=${f[4]}
    [[ $result == repeat ]] && continue
    case $reason in
    blocked) attention_raise "$title" "" "" "$class" "$thread" ;;
    done | failed) attention_done "Thread $reason: $title" ;;
    phase) detach "$ULTRON_ROOT/bin/ultron" notify --phone-only "$title" "" ;;
    esac
  done
}
