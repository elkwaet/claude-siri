#!/usr/bin/env bash
# Speak text with the computer's built-in voice, in the background, and return at once.
# Several calls at once (parallel agent sessions) queue up and speak one after another.
#   speak.sh "text"        or        echo "text" | speak.sh
# macOS: say. Linux: spd-say, espeak-ng or espeak. Windows / WSL: PowerShell System.Speech.
# Optional:
#   SAY_VOICE      voice name (default: the system voice)
#   SAY_RATE       words per minute (default: the system rate)
#   SAY_MAX_CHARS  longest text read, in characters (default 10000, 0 = no limit).
#                  A longer text is cut at the end of a sentence.
# Stop the voice and empty the queue with ../chut/chut.sh.
set -u

if [ $# -gt 0 ]; then text="$*"; else text="$(cat)"; fi

max="${SAY_MAX_CHARS:-10000}"
case "$max" in ''|*[!0-9]*) echo "speak.sh: SAY_MAX_CHARS must be a whole number, got '$max'" >&2; exit 64 ;; esac

# Turn markdown into text for the ear: code blocks and tables are announced, not read; links keep
# their text; URLs, HTML tags and markdown marks go; each line ends as a sentence. Perl counts in
# characters (UTF-8), not bytes, so accented text is cut where it should be.
# shellcheck disable=SC2016  # a perl program, single-quoted on purpose
clean='
  my $max = $ENV{SAY_MAX}; my $t = do { local $/; <STDIN> }; $t = "" unless defined $t;
  $t =~ s/\r\n?/\n/g;
  $t =~ s/^[ \t]*(`{3,}|~{3,})[^\n]*\n.*?(?:^[ \t]*\1[ \t]*$|\z)/\nBloc de code.\n/gms;
  $t =~ s/(?:^[ \t]*\|[^\n]*(?:\n|\z))+/\nTableau.\n/gm;
  $t =~ s/!\[([^\]]*)\]\([^)]*\)/$1/g;
  $t =~ s/\[([^\]]+)\]\([^)]*\)/$1/g;
  $t =~ s{<https?://[^>\s]+>}{lien}g;
  $t =~ s{\bhttps?://[^\s)>\]]*[^\s)>\].,;:!?]}{lien}g;
  $t =~ s{</?[A-Za-z][^>\n]*>}{}g;
  $t =~ s/`+([^`\n]*)`+/$1/g; $t =~ s/`//g;
  $t =~ s/^[ \t]*([-*_])(?:[ \t]*\1){2,}[ \t]*$//gm;
  $t =~ s/^[ \t]*#{1,6}[ \t]+//gm;
  $t =~ s/^[ \t]*(?:>[ \t]?)+//gm;
  $t =~ s/^[ \t]*(?:[-*+]|\d+[.)])[ \t]+//gm;
  $t =~ s/\*+//g; $t =~ s/~~//g; $t =~ s/(?<!\w)_+|_+(?!\w)//g;
  my @l = grep { length } map { s/^\s+|\s+$//gr } split /\n/, $t;
  $_ .= "." for grep { !/[.!?:;,\x{2026}]$/ } @l[0 .. $#l - 1];
  $t = join " ", @l;
  $t =~ s/\s+/ /g;
  if ($max > 0 && length($t) > $max) {
    my $w = substr($t, 0, $max + 1); my $cut;
    if ($w =~ /\A(.*[.!?\x{2026}])\s/s && length($1) <= $max && length($1) >= $max / 2) { $cut = $1 }
    elsif ($w =~ /\A(.*\S)\s/s && length($1) <= $max) { $cut = $1 }
    else { $cut = substr($t, 0, $max) }
    $t = "$cut \x{2026} La suite est \x{e0} l\x{2019}\x{e9}cran.";
  }
  print $t;'
if command -v perl >/dev/null 2>&1; then
  text="$(printf '%s' "$text" | SAY_MAX="$max" perl -CSD -e "$clean")"
else
  # No perl: strip the marks only, and cut in bytes.
  text="$(printf '%s' "$text" | tr -d '`*_#>' | tr '\n\r\t' '   ')"
  [ "$max" -gt 0 ] && text="$(printf '%s' "$text" | head -c "$max")"
fi
[ -n "${text// /}" ] || { echo "speak.sh: nothing to say" >&2; exit 1; }

voice="${SAY_VOICE:-}"
rate="${SAY_RATE:-}"

# Text always goes in on stdin, so text starting with "-" is never read as an option.
speak() {
if command -v say >/dev/null 2>&1; then
  args=(-f -)
  [ -n "$voice" ] && args+=(-v "$voice")
  [ -n "$rate" ] && args+=(-r "$rate")
  printf '%s' "$text" | say "${args[@]}"
elif command -v spd-say >/dev/null 2>&1; then
  args=(-e)
  [ -n "$voice" ] && args+=(-y "$voice")
  printf '%s' "$text" | spd-say -w "${args[@]}"
elif command -v espeak-ng >/dev/null 2>&1 || command -v espeak >/dev/null 2>&1; then
  bin="$(command -v espeak-ng || command -v espeak)"
  args=(--stdin)
  [ -n "$voice" ] && args+=(-v "$voice")
  [ -n "$rate" ] && args+=(-s "$rate")
  printf '%s' "$text" | "$bin" "${args[@]}"
elif command -v powershell.exe >/dev/null 2>&1; then
  printf '%s' "$text" | powershell.exe -NoProfile -Command \
    'Add-Type -AssemblyName System.Speech; (New-Object System.Speech.Synthesis.SpeechSynthesizer).Speak([Console]::In.ReadToEnd())'
fi
}

if ! command -v say >/dev/null 2>&1 && ! command -v spd-say >/dev/null 2>&1 && ! command -v espeak-ng >/dev/null 2>&1 \
   && ! command -v espeak >/dev/null 2>&1 && ! command -v powershell.exe >/dev/null 2>&1; then
  echo "speak.sh: no text-to-speech engine found. On Linux install espeak-ng or speech-dispatcher." >&2
  exit 2
fi

# One voice at a time: updates from parallel sessions wait their turn instead of talking over
# each other. The lock is a file created with bash's noclobber, which is O_EXCL in the shell
# itself: `mkdir` is not exclusive under uutils coreutils (0.10.0 on GitHub's ubuntu-latest),
# where several callers can all "succeed" at once. The lock holds the speaker's PID: a lock whose
# PID is gone is stale, however long the reading. An empty lock older than a minute is stale too
# (a crash between creating and writing it, or a lock left by an older version).
# chut.sh rewrites the generation file: every call queued before that gives up its turn.
dir="${TMPDIR:-/tmp}"
lock="$dir/claude-say.lockfile"
gen_file="$dir/claude-say.gen"
gen="$(cat "$gen_file" 2>/dev/null || true)"
(
  me="$(exec sh -c 'echo $PPID')"
  flushed() { [ "$(cat "$gen_file" 2>/dev/null || true)" != "$gen" ]; }
  until ( set -C; printf '%s\n' "$me" > "$lock" ) 2>/dev/null; do
    flushed && exit 0
    owner="$(cat "$lock" 2>/dev/null || true)"
    if [ -n "$owner" ]; then
      if ! kill -0 "$owner" 2>/dev/null && [ "$(cat "$lock" 2>/dev/null || true)" = "$owner" ]; then rm -f "$lock"; fi
    elif [ -n "$(find "$lock" -maxdepth 0 -mmin +1 2>/dev/null)" ]; then
      rm -f "$lock"
    fi
    sleep 0.3
  done
  trap 'rm -f "$lock"' EXIT
  flushed && exit 0
  speak
) >/dev/null 2>&1 &

echo "speaking: $text"
