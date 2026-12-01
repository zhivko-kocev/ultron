# shellcheck shell=bash
# ultron bench DIR [--brief ID]: the bench for working on a folder by hand: the editor on DIR (workspace 5), a shell
# in DIR (workspace 4) and, with --brief, Jocasta's page ID (workspace 2). Like any shown window, nothing moves you:
# the bar marks the workspaces. Jocasta's bench device runs it when you take the wheel of a thread
# (`<command> <worktree> --brief thread-<id>`).

_BENCH_USAGE="usage: ultron bench DIR [--brief ID]"

cmd_bench() {
  local dir="" brief=""
  while (($#)); do
    case $1 in
    --brief)
      brief=${2:?--brief needs a page id}
      shift 2
      ;;
    -*) die "$_BENCH_USAGE" ;;
    *)
      [[ -z "$dir" ]] || die "$_BENCH_USAGE"
      dir=$1
      shift
      ;;
    esac
  done
  [[ -n "$dir" ]] || die "$_BENCH_USAGE"
  [[ -d "$dir" ]] || die "bench: no such folder: $dir"
  dir=$(realpath -- "$dir")
  "$ULTRON_ROOT/bin/ultron" show code "$dir"
  "$ULTRON_ROOT/bin/ultron" show watch --cwd "$dir" --title "bench ${dir##*/}" -- "${SHELL:-/bin/bash}"
  if [[ -n "$brief" ]]; then
    have jocasta || die "bench: Jocasta isn't installed, so page $brief can't open (ultron install agents)"
    detach jocasta view "$brief"
    echo "opened Jocasta's page $brief on workspace 2"
  fi
}
