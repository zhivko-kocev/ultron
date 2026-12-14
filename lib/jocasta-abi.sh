# shellcheck shell=bash
# ultron's side of Jocasta's interface (Jocasta's docs/abi.md): every jq program that reads a Jocasta format lives
# here, so attentiond, the bar, notes, doctor and tests/jocasta-abi.sh read the formats one way. tests/jocasta-abi.sh
# runs them over Jocasta's own samples (tests/fixtures/jocasta-abi/, or $JOCASTA_ABI_SAMPLES in Jocasta's CI).

# One notifications.jsonl line: reason, title (one line), result, class for the attention queue (approve; any
# other blocked line, a line without a class included, is a question) and the pane as the thread ("" for none).
# shellcheck disable=SC2016 # jq programs: their $ are jq's
JABI_NOTIFICATION='(.reason // ""), (.title // "" | gsub("[\n\t]"; " ")), (.result // ""),
  (if .class == "approve" then "approve" else "question" end), (.paneId // "" | tostring | gsub("[\n\t]"; " "))'

# `jocasta status --json`: schema, needsYou and underway (thread counts), front project ("" for none), today's spend,
# the day's budget and the 5h window's percent used (each whole dollars or percent, "" when absent), one per line.
JABI_STATUS='(.schema // 0), (.needsYou // 0), (.underway // 0), (.front.project // "" | strings),
  (.spendToday // "" | if . == "" then "" else floor end), (.budgetDay // "" | if . == "" then "" else floor end),
  ([.quota[]? | select(.window == "5h") | .used * 100 | round][0] // "")'

# The device file's format version (0 when it has none).
JABI_PLATFORM_VERSION='.version // 0'

# palette.json: true when every colour ultron writes is #rrggbb and the font, when present, is a string.
JABI_PALETTE_OK='(.colors | type == "object") and ([("bg-0", "bg-1", "bg-2", "bg-3", "fg", "fg-2", "fg-3", "comment",
  "blue", "cyan", "yellow", "red", "green", "purple", "orange") as $c | .colors[$c] | strings
  | select(test("^#[0-9a-fA-F]{6}$"))] | length == 15) and ((.font // "") | type == "string")'

# jabi_notification LINE: JABI_NOTIFICATION's five lines; nothing when LINE isn't JSON.
jabi_notification() { jq -r "$JABI_NOTIFICATION" <<<"$1" 2>/dev/null || true; }

# jabi_status JSON: JABI_STATUS's seven lines; nothing when JSON isn't JSON.
jabi_status() { jq -r "$JABI_STATUS" <<<"$1" 2>/dev/null || true; }

# jabi_platform_version FILE
jabi_platform_version() { jq -r "$JABI_PLATFORM_VERSION" "$1" 2>/dev/null || echo 0; }

# jabi_palette_ok FILE: 0 when FILE is a palette Jocasta can read.
jabi_palette_ok() { jq -e "$JABI_PALETTE_OK" "$1" >/dev/null 2>&1; }
