#!/bin/sh
# =============================================================================
# Claude Code — two-column status line
# =============================================================================
# A POSIX-sh status line for Claude Code, sized from the real window width.
#
#   LEFT  column (flush left) : workspace  branch   model  effort
#   RIGHT column (flush right): ctx   5h   7d
#
# The center gap is computed from $COLUMNS, so both columns stay pinned to their
# sides and nothing overflows — at any window size (80x24 is the minimum target).
# When the content does not fit (e.g. a long branch on a narrow window) the LEFT
# column degrades gracefully:  drop effort -> truncate branch -> drop model ->
# drop branch.  The RIGHT column (ctx / 5h / 7d) and the folder are protected.
#
# Requires: jq, git (optional, used only to show the branch).
# =============================================================================

export LC_ALL=en_US.UTF-8
input=$(cat)

# --- Parse all JSON fields in a single jq call (newline-separated) -----------
{
  read -r cwd
  read -r model
  read -r effort
  read -r ctx_used
  read -r five_pct
  read -r five_reset
  read -r seven_pct
  read -r seven_reset
} <<EOF
$(echo "$input" | jq -r '
  (.workspace.current_dir // .cwd // ""),
  (.model.display_name // "unknown"),
  (.effort.level // ""),
  (.context_window.used_percentage // ""),
  (.rate_limits.five_hour.used_percentage // ""),
  (.rate_limits.five_hour.resets_at // ""),
  (.rate_limits.seven_day.used_percentage // ""),
  (.rate_limits.seven_day.resets_at // "")
')
EOF

# --- Usable width ------------------------------------------------------------
# Claude Code exports the real terminal size as $COLUMNS (v2.1.153+). It renders
# the status line after a ~2-col left gutter and shows it up to ~2 cols from the
# right edge, so we pull the right column in by CHROME columns: gutter 2 + CHROME
# 4 leaves a ~2-col margin on BOTH sides. Raise CHROME if you ever see a trailing
# "…" at the right edge; lower it for an even tighter right margin.
CHROME=4
case "$COLUMNS" in
  ''|*[!0-9]*) win=80 ;;                                   # not a number -> assume 80
  *)           [ "$COLUMNS" -ge 40 ] && win="$COLUMNS" || win=80 ;;
esac
cols=$(( win - CHROME ))
[ "$cols" -lt 20 ] && cols=20

# --- Workspace: "~" for $HOME, basename only when the path is long -----------
case "$cwd" in
  "$HOME"*) workspace="~${cwd#"$HOME"}" ;;
  *)        workspace="$cwd" ;;
esac
[ -z "$workspace" ] && workspace="~"
[ "$(printf '%s' "$workspace" | wc -m | tr -d ' ')" -gt 14 ] && workspace=$(basename "$workspace")

# --- Git branch (falls back to short SHA, then "—") --------------------------
branch=$(git --no-optional-locks -C "$cwd" branch --show-current 2>/dev/null)
[ -z "$branch" ] && branch=$(git --no-optional-locks -C "$cwd" rev-parse --short HEAD 2>/dev/null)
[ -z "$branch" ] && branch="—"

# --- Helper: "2h30m" / "4d6h" / "now" until a reset timestamp ----------------
fmt_remaining() {
  diff=$(( $1 - $(date +%s) ))
  [ "$diff" -le 0 ] && { echo "now"; return; }
  if [ "$diff" -ge 86400 ]; then echo "$((diff/86400))d$((diff%86400/3600))h"
  else                           echo "$((diff/3600))h$((diff%3600/60))m"
  fi
}

# --- Build each segment's text -----------------------------------------------
[ -n "$ctx_used" ] && ctx_seg="ctx $(printf '%.0f' "$ctx_used")%" || ctx_seg="ctx —"

five_seg=""
if [ -n "$five_pct" ]; then
  pct=$(printf '%.0f' "$five_pct")
  [ -n "$five_reset" ] && five_seg="5h ${pct}% $(fmt_remaining "$five_reset")" || five_seg="5h ${pct}%"
fi

seven_seg=""
if [ -n "$seven_pct" ]; then
  pct=$(printf '%.0f' "$seven_pct")
  [ -n "$seven_reset" ] && seven_seg="7d ${pct}% $(fmt_remaining "$seven_reset")" || seven_seg="7d ${pct}%"
fi

# --- Visibility flags (1 = show); the degradation loop turns them off --------
show_branch=1; [ "$branch" = "—" ] && show_branch=0
show_model=1
show_effort=1; [ -z "$effort" ]    && show_effort=0
show_5h=1;     [ -z "$five_seg" ]  && show_5h=0
show_7d=1;     [ -z "$seven_seg" ] && show_7d=0
branch_disp="$branch"

plen() { printf '%s' "$1" | wc -m | tr -d ' '; }   # printable length (multibyte-aware)

# Rebuild the plain LEFT/RIGHT strings (used for width math) from the flags.
build_plain() {
  [ "$show_branch" = 1 ] && pl_left="${workspace} ${branch_disp}" || pl_left="$workspace"
  if [ "$show_model" = 1 ]; then
    pl_left="${pl_left}  ${model}"
    [ "$show_effort" = 1 ] && pl_left="${pl_left} ${effort}"
  fi
  pl_right="$ctx_seg"
  [ "$show_5h" = 1 ] && pl_right="${pl_right}  ${five_seg}"
  [ "$show_7d" = 1 ] && pl_right="${pl_right}  ${seven_seg}"
}

fits() {
  build_plain
  [ $(( $(plen "$pl_left") + $(plen "$pl_right") + 1 )) -le "$cols" ]
}

# --- Degradation: shrink the LEFT column until everything fits ----------------
# Kept longest -> sacrificed first:
#   workspace > ctx > 5h > 7d > model > branch-length > effort
while ! fits; do
  if   [ "$show_effort" = 1 ]; then show_effort=0
  elif [ "$show_branch" = 1 ] && [ "$(plen "$branch_disp")" -gt 6 ]; then
    stem=${branch_disp%…}
    branch_disp="$(printf '%s' "$stem" | cut -c1-$(( $(plen "$stem") - 1 )) )…"
  elif [ "$show_7d" = 1 ];     then show_7d=0
  elif [ "$show_5h" = 1 ];     then show_5h=0
  elif [ "$show_model" = 1 ];  then show_model=0
  elif [ "$show_branch" = 1 ]; then show_branch=0
  else
    w=$(plen "$workspace")
    [ "$w" -le 3 ] && break
    workspace="$(printf '%s' "$workspace" | cut -c1-$(( w - 1 )) )"
  fi
done

# --- Compose the colored output ----------------------------------------------
DIM='\033[2m'; BOLD='\033[1m'; RST='\033[0m'

if [ "$show_branch" = 1 ]; then
  left=$(printf "${BOLD}%s${RST} ${DIM}%s${RST}" "$workspace" "$branch_disp")
else
  left=$(printf "${BOLD}%s${RST}" "$workspace")
fi
if [ "$show_model" = 1 ]; then
  left=$(printf '%s  %s' "$left" "$model")
  [ "$show_effort" = 1 ] && left=$(printf "%s ${DIM}%s${RST}" "$left" "$effort")
fi

right=$(printf "${DIM}%s${RST}" "$ctx_seg")
[ "$show_5h" = 1 ] && right=$(printf "%s  ${DIM}%s${RST}" "$right" "$five_seg")
[ "$show_7d" = 1 ] && right=$(printf "%s  ${DIM}%s${RST}" "$right" "$seven_seg")

# --- Print: LEFT + computed gap + RIGHT --------------------------------------
gap=$(( cols - $(plen "$pl_left") - $(plen "$pl_right") ))
[ "$gap" -lt 1 ] && gap=1
printf '%b%*s%b\n' "$left" "$gap" "" "$right"
