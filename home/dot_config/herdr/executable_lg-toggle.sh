#!/usr/bin/env bash
exec 2>>/tmp/herdr-lg.log

MODE="$1" # "split" or "tab"
WS="${HERDR_ACTIVE_WORKSPACE_ID:-default}"
STATE="/tmp/herdr-lg-${MODE}-${WS}"
HERDR="${HERDR_BIN_PATH:-herdr}"

read -r ID TAB_ID < "$STATE" 2>/dev/null

# Open lazygit where the active pane is now. HERDR_ACTIVE_PANE_CWD is the
# directory the pane's shell started in and does not follow `cd`;
# foreground_cwd does. Fall back to the start directory if the lookup fails.
pane_field() {
  printf '%s' "$PANE" | grep -oE "\"$1\"[[:space:]]*:[[:space:]]*\"[^\"]+\"" | head -n 1 | cut -d'"' -f4
}
PANE=$("$HERDR" pane get "$HERDR_ACTIVE_PANE_ID")
CWD=$(pane_field foreground_cwd)
[ -n "$CWD" ] || CWD=$(pane_field cwd)
[ -n "$CWD" ] || CWD="$HERDR_ACTIVE_PANE_CWD"

if [ "$MODE" = "split" ]; then
  if [ -n "$ID" ] && "$HERDR" pane list | grep -q "\"$ID\""; then
    if [ "$HERDR_ACTIVE_PANE_ID" = "$ID" ]; then
      "$HERDR" pane close "$ID" && rm -f "$STATE"
    else
      "$HERDR" pane focus --direction right --pane "$HERDR_ACTIVE_PANE_ID"
    fi
  else
    OUT=$("$HERDR" pane split "$HERDR_ACTIVE_PANE_ID" --direction right --ratio 0.30 --cwd "$CWD")
    ID=$(printf '%s' "$OUT" | grep -oE '"pane_id"[[:space:]]*:[[:space:]]*"[^"]+"' | head -n 1 | cut -d'"' -f4)
    if [ -n "$ID" ]; then
      echo "$ID" > "$STATE"
      sleep 0.2
      "$HERDR" pane run "$ID" "lazygit; rm -f \"$STATE\"; exit"
    fi
  fi

elif [ "$MODE" = "tab" ]; then
  if [ -n "$ID" ] && "$HERDR" pane list | grep -q "\"$ID\""; then
    if [ "$HERDR_ACTIVE_PANE_ID" = "$ID" ]; then
      "$HERDR" pane close "$ID" && rm -f "$STATE"
    else
      "$HERDR" tab focus "$TAB_ID"
    fi
  else
    OUT=$("$HERDR" tab create --workspace "$HERDR_ACTIVE_WORKSPACE_ID" --label "lazygit" --cwd "$CWD")
    ID=$(printf '%s' "$OUT" | grep -oE '"pane_id"[[:space:]]*:[[:space:]]*"[^"]+"' | head -n 1 | cut -d'"' -f4)
    TAB_ID=$(printf '%s' "$OUT" | grep -oE '"tab_id"[[:space:]]*:[[:space:]]*"[^"]+"' | head -n 1 | cut -d'"' -f4)
    if [ -n "$ID" ]; then
      echo "$ID $TAB_ID" > "$STATE"
      sleep 0.2
      "$HERDR" pane run "$ID" "lazygit; rm -f \"$STATE\"; exit"
    fi
  fi
fi
