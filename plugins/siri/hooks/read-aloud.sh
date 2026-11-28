#!/usr/bin/env bash
# Stop hook: read Claude Code's final reply aloud with speak.sh.
# Gets the hook input (JSON) on stdin and reads its last_assistant_message field.
# Stays quiet once after /chut (chut.sh --skip-next-reply), so the answer to /chut is not read.
set -u
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
mute="${TMPDIR:-/tmp}/claude-say.skip-next-reply"

if [ -e "$mute" ]; then
  # Only a fresh marker counts: an old one (a /chut whose reply never reached this hook)
  # must not silence an unrelated reply later on.
  fresh="$(find "$mute" -maxdepth 0 -mmin -2 2>/dev/null)"
  rm -f "$mute"
  if [ -n "$fresh" ]; then cat >/dev/null; exit 0; fi
fi

if ! command -v jq >/dev/null 2>&1; then
  echo "read-aloud.sh: jq is needed to read the hook input (macOS: brew install jq)." >&2
  exit 0
fi

input="$(cat)"
msg="$(printf '%s' "$input" | jq -r '.last_assistant_message // empty')"
[ -n "$msg" ] || exit 0

# Keep the reply for /again: one copy per working directory (so parallel sessions in different
# projects do not mix) and one global copy as a fallback.
dir="${TMPDIR:-/tmp}"
cwd="$(printf '%s' "$input" | jq -r '.cwd // empty')"
if [ -n "$cwd" ]; then
  # Same path form as again.sh (pwd -P), so a symlinked folder gives the same key on both sides.
  cwd="$(cd "$cwd" 2>/dev/null && pwd -P || printf '%s' "$cwd")"
  printf '%s' "$msg" > "$dir/claude-say.last-reply.$(printf '%s' "$cwd" | cksum | cut -d' ' -f1)"
fi
printf '%s' "$msg" > "$dir/claude-say.last-reply"

printf '%s' "$msg" | bash "$here/../skills/say/speak.sh" >/dev/null 2>&1
exit 0
