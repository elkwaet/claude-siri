#!/usr/bin/env bash
# Stop the voice now: cut the text being read and drop every text still waiting its turn.
#   shut.sh                      stop (usable from a keyboard shortcut or a terminal)
#   shut.sh --skip-next-reply    also stay quiet for the next reply read by the Stop hook,
#                                so the answer to /shut is not read aloud (used by /shut)
# Works with speak.sh from the say skill: same lock and generation files, in $TMPDIR.
set -u

dir="${TMPDIR:-/tmp}"
lock="$dir/claude-say.lockfile"
gen_file="$dir/claude-say.gen"
mute="$dir/claude-say.skip-next-reply"

skip=0
for arg in "$@"; do
  case "$arg" in
    --skip-next-reply) skip=1 ;;
    -h|--help) sed -n '2,6p' "${BASH_SOURCE[0]:-$0}"; exit 0 ;;
    *) echo "shut.sh: unknown option $arg" >&2; exit 64 ;;
  esac
done

# 1. A new generation: queued calls see it and give up their turn.
printf '%s-%s\n' "$$" "$(date +%s)" > "$gen_file"
[ "$skip" = 1 ] && : > "$mute"

# 2. The speaker holding the lock: stop its voice engine (its child processes). Its own exit
#    trap then releases the lock.
owner="$(cat "$lock" 2>/dev/null || true)"
case "$owner" in ''|*[!0-9]*) owner="" ;; esac
stopped=0
if [ -n "$owner" ] && kill -0 "$owner" 2>/dev/null; then
  for pid in $(ps -A -o pid= -o ppid= 2>/dev/null | awk -v p="$owner" '$2 == p {print $1}'); do
    kill "$pid" 2>/dev/null && stopped=1
  done
fi

if [ "$stopped" = 1 ]; then echo "shut: voix coupée."; else echo "shut: rien en cours de lecture."; fi
