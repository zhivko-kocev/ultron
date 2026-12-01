#!/usr/bin/env bash
# Jocasta's palette and the bar. Jocasta's rule: fg and fg-2 have 4.5:1 contrast and fg-3 and comment 3:1 on bg-0,
# bg-1 and bg-2, for every theme. Dim text is the theme's MUTED unless it is under 3:1 there, then FG_DIM (the bar:
# on BG).
set -euo pipefail
cd "$(dirname "$0")/.."
export HOME
HOME=$(mktemp -d)
trap 'rm -rf "$HOME"' EXIT
export ULTRON_ROOT=$PWD XDG_RUNTIME_DIR=$HOME/run
# shellcheck source=../lib/common.sh
source lib/common.sh
# shellcheck source=../lib/cmd/apply.sh
source lib/cmd/apply.sh
fail() {
  echo "FAIL palette: $*"
  exit 1
}
mkdir -p "$HOME/.jocasta/agent"
# theme WANT: the colour fg-3 and comment must get.
check() {
  theme_load "$1"
  _apply_palette Mono
  local got
  got=$(jq -r '[.colors["fg-3"], .colors.comment] | join(" ")' "$HOME/.jocasta/agent/palette.json")
  [[ "$got" == "#$2 #$2" ]] || fail "$1: fg-3 and comment are $got, want #$2"
}
check nord d8dee9         # MUTED 4c566a on 3b4252 is 1.3:1
check gruvbox-dark 928374 # MUTED 928374 on 3c3836 is 3.2:1
# ratio A B: the WCAG contrast ratio of two #rrggbb colours, computed here apart from apply.sh.
ratio() {
  awk -v a="${1#\#}" -v b="${2#\#}" 'function h(s, i) { return index("0123456789abcdef", tolower(substr(s, i, 1))) - 1 }
    function ch(s, i) { c = (h(s, i) * 16 + h(s, i + 1)) / 255; return c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ^ 2.4 }
    function lum(s) { return 0.2126 * ch(s, 1) + 0.7152 * ch(s, 3) + 0.0722 * ch(s, 5) }
    BEGIN { x = lum(a); y = lum(b); if (x < y) { t = x; x = y; y = t }; printf "%.6f", (x + 0.05) / (y + 0.05) }'
}
for f in themes/*.conf; do
  name=${f##*/}
  name=${name%.conf}
  theme_load "$name"
  _apply_palette Mono
  while read -r colour least; do
    for ground in bg-0 bg-1 bg-2; do
      got=$(jq -r --arg c "$colour" --arg g "$ground" '"\(.colors[$c]) \(.colors[$g])"' "$HOME/.jocasta/agent/palette.json")
      r=$(ratio "${got% *}" "${got#* }")
      awk -v r="$r" -v l="$least" 'BEGIN { exit !(r >= l) }' ||
        fail "$name: $colour on $ground is $r:1, under $least (${got% *} on ${got#* })"
    done
  done <<<$'fg 4.5\nfg-2 4.5\nfg-3 3\ncomment 3'
done
# The bar: theme WANT: the MUTED line `ultron apply` writes for the bar.
export ULTRON_GEN=$HOME/gen
mkdir -p "$ULTRON_GEN"
bar() {
  theme_load "$1"
  _render templates/colors.tmpl "$ULTRON_GEN/colors" "BAR_MUTED=$(_apply_dim "${_THEME[BG]}")"
  grep -qx "MUTED=#$2" "$ULTRON_GEN/colors" || fail "$1: the bar's MUTED isn't #$2: $(grep MUTED= "$ULTRON_GEN/colors")"
}
bar nord d8dee9         # MUTED 4c566a on 2e3440 is 1.7:1
bar gruvbox-dark 928374 # MUTED 928374 on 282828 is 4.0:1
_contrast_ok 777777 ffffff || fail "#777777 on white is 4.48:1, over 3"
if _contrast_ok 999999 ffffff; then fail "#999999 on white is 2.8:1"; fi
_contrast_ok 767676 ffffff 4.5 || fail "#767676 on white is 4.54:1"
if _contrast_ok 777777 ffffff 4.5; then fail "#777777 on white is 4.48:1, under 4.5"; fi
echo "palette ok"
