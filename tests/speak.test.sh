#!/usr/bin/env bash
# Unit tests for plugins/siri/skills/say/speak.sh, using fake voice engines (no audio needed).
#   bash tests/speak.test.sh
# "check && ok || bad" is the house style, and SAY_ENV is split into words on purpose.
# shellcheck disable=SC2015,SC2086
set -u
here="$(cd "$(dirname "$0")" && pwd)"
speak="$here/../plugins/siri/skills/say/speak.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
pass=0; fail=0
ok()   { pass=$((pass+1)); echo "  ok   $1"; }
bad()  { fail=$((fail+1)); echo "  FAIL $1"; [ -n "${2:-}" ] && echo "       $2"; }

# A fake engine records its arguments and the text it got on stdin, one line per call.
fake() { # fake <name> <dir> [delay]
  mkdir -p "$2"
  cat > "$2/$1" <<F
#!/bin/sh
sleep ${3:-0}
printf '%s|%s|%s\n' "\$(perl -MTime::HiRes=time -e 'printf "%d", time*1e9')" "\$*" "\$(cat)" >> "$work/log.$1"
F
  chmod +x "$2/$1"
}
# The base tools, without any voice engine: on macOS /usr/bin holds the real say, which must not
# answer in place of the fakes.
sys="$work/sys"; mkdir -p "$sys"
for t in bash sh cat tr cut head tail find sleep rm perl date awk ps mkdir wc seq env dirname sed cksum nohup; do
  p="$(command -v "$t")" && ln -sf "$p" "$sys/$t"
done
# Run speak.sh with only the given bin dir (plus the base tools) on PATH.
run() { local bin="$1"; shift; env -i HOME="$HOME" TMPDIR="$work/tmp" PATH="$bin:$sys" ${SAY_ENV:-} bash "$speak" "$@"; }
waitlog() { for _ in $(seq 1 50); do [ -f "$1" ] && [ "$(wc -l < "$1")" -ge "$2" ] && return 0; sleep 0.1; done; return 1; }
# Portable clocks: macOS date has no %N, and touch -d only takes an ISO date there.
now_ms() { perl -MTime::HiRes=time -e 'printf "%d", time*1000'; }
ago5() { date -v-5M +%Y%m%d%H%M 2>/dev/null || date -d '5 minutes ago' +%Y%m%d%H%M; }
# The text the engine got on its last call, and its length in characters (not bytes).
spoken() { tail -n 1 "$1" | cut -d'|' -f3-; }
chars() { perl -CSD -ne 'chomp; print length' ; }
mkdir -p "$work/tmp"

echo "speak.sh"

# 1. argument text reaches the engine on stdin
fake espeak-ng "$work/b1"; rm -f "$work/log.espeak-ng"
out="$(run "$work/b1" "Tests pass. Your call.")"
waitlog "$work/log.espeak-ng" 1 && grep -q '|--stdin|Tests pass. Your call.$' "$work/log.espeak-ng" \
  && ok "argument text goes to the engine on stdin" || bad "argument text goes to the engine on stdin" "$(cat "$work/log.espeak-ng" 2>/dev/null)"
[ "$out" = "speaking: Tests pass. Your call." ] && ok "prints what it speaks" || bad "prints what it speaks" "$out"

# 2. stdin text
rm -f "$work/log.espeak-ng"
echo "deploy done" | run "$work/b1" >/dev/null
waitlog "$work/log.espeak-ng" 1 && grep -q '|deploy done$' "$work/log.espeak-ng" && ok "reads text from stdin" || bad "reads text from stdin"

# 3. text starting with a dash is not an option
rm -f "$work/log.espeak-ng"
run "$work/b1" "-v is not a flag" >/dev/null
waitlog "$work/log.espeak-ng" 1 && grep -q '|--stdin|-v is not a flag$' "$work/log.espeak-ng" && ok "leading dash is spoken, not parsed" || bad "leading dash is spoken, not parsed" "$(cat "$work/log.espeak-ng")"

# 4. markdown stripped, newlines flattened
rm -f "$work/log.espeak-ng"
run "$work/b1" $'**Done.** Run `npm test`\n# next' >/dev/null
waitlog "$work/log.espeak-ng" 1 && grep -q '|Done. Run npm test. next$' "$work/log.espeak-ng" && ok "strips markdown, each line ends as a sentence" || bad "strips markdown, each line ends as a sentence" "$(cat "$work/log.espeak-ng")"

# 5. length limit: 10 000 characters by default, cut at the end of a sentence, counted in characters
note=" … La suite est à l’écran."
rm -f "$work/log.espeak-ng"
long="$(for _ in $(seq 1 600); do printf 'Phrase numéro un. '; done)"   # 18 x 600 = 10 800 characters
run "$work/b1" "$long" >/dev/null
waitlog "$work/log.espeak-ng" 1; got="$(spoken "$work/log.espeak-ng")"; body="${got%"$note"}"
n="$(printf '%s\n' "$body" | chars)"
[ "$body" != "$got" ] && [ "$n" -le 10000 ] && [ "$n" -gt 9900 ] && ok "default limit is 10 000 characters (got $n) and says the rest is on screen" \
  || bad "default limit is 10 000 characters" "got $n: ...${got: -60}"
case "$body" in *"un.") ok "cuts at the end of a sentence" ;; *) bad "cuts at the end of a sentence" "...${body: -40}" ;; esac

rm -f "$work/log.espeak-ng"
SAY_ENV="SAY_MAX_CHARS=40" run "$work/b1" "Le build passe. Les tests aussi. Le déploiement attend ton accord." >/dev/null
waitlog "$work/log.espeak-ng" 1; got="$(spoken "$work/log.espeak-ng")"
[ "$got" = "Le build passe. Les tests aussi.$note" ] && ok "SAY_MAX_CHARS sets the limit" || bad "SAY_MAX_CHARS sets the limit" "$got"

rm -f "$work/log.espeak-ng"
SAY_ENV="SAY_MAX_CHARS=600" run "$work/b1" "$(printf 'é%.0s' $(seq 1 900))" >/dev/null
waitlog "$work/log.espeak-ng" 1; got="$(spoken "$work/log.espeak-ng")"; n="$(printf '%s\n' "${got%"$note"}" | chars)"
[ "$n" -eq 600 ] && ok "counts accented text in characters, not bytes" || bad "counts accented text in characters, not bytes" "got $n"

rm -f "$work/log.espeak-ng"
SAY_ENV="SAY_MAX_CHARS=0" run "$work/b1" "$long" >/dev/null
waitlog "$work/log.espeak-ng" 1; got="$(spoken "$work/log.espeak-ng")"; n="$(printf '%s\n' "$got" | chars)"
[ "$n" -eq 10799 ] && ok "SAY_MAX_CHARS=0 means no limit" || bad "SAY_MAX_CHARS=0 means no limit" "got $n"

err="$(SAY_ENV="SAY_MAX_CHARS=abc" run "$work/b1" "hi" 2>&1 >/dev/null)"; code=$?
[ $code -eq 64 ] && ok "rejects a SAY_MAX_CHARS that is not a number" || bad "rejects a SAY_MAX_CHARS that is not a number" "code $code: $err"

# 6. empty text
run "$work/b1" "   " >/dev/null 2>&1; [ $? -eq 1 ] && ok "empty text exits 1" || bad "empty text exits 1"

# 7. voice and rate options
rm -f "$work/log.espeak-ng"
SAY_ENV="SAY_VOICE=en-us SAY_RATE=210" run "$work/b1" "hi" >/dev/null
waitlog "$work/log.espeak-ng" 1 && grep -q '|--stdin -v en-us -s 210|hi$' "$work/log.espeak-ng" && ok "SAY_VOICE and SAY_RATE reach espeak" || bad "SAY_VOICE and SAY_RATE reach espeak" "$(cat "$work/log.espeak-ng")"

# 8. engine preference: macOS say wins, with -f -
fake say "$work/b2"; fake espeak-ng "$work/b2"; rm -f "$work/log.say" "$work/log.espeak-ng"
SAY_ENV="SAY_VOICE=Samantha SAY_RATE=200" run "$work/b2" "mac" >/dev/null
waitlog "$work/log.say" 1 && grep -q '|-f - -v Samantha -r 200|mac$' "$work/log.say" && [ ! -f "$work/log.espeak-ng" ] \
  && ok "prefers macOS say with -f - and options" || bad "prefers macOS say with -f - and options" "$(cat "$work/log.say" 2>/dev/null)"

# 9. spd-say used with -w -e
fake spd-say "$work/b3"; rm -f "$work/log.spd-say"
run "$work/b3" "linux" >/dev/null
waitlog "$work/log.spd-say" 1 && grep -q '|-w -e|linux$' "$work/log.spd-say" && ok "uses spd-say with -w -e" || bad "uses spd-say with -w -e" "$(cat "$work/log.spd-say" 2>/dev/null)"

# 10. PowerShell on WSL / Windows
fake powershell.exe "$work/b4"; rm -f "$work/log.powershell.exe"
run "$work/b4" "windows" >/dev/null
waitlog "$work/log.powershell.exe" 1 && grep -q 'System.Speech.*|windows$' "$work/log.powershell.exe" && ok "uses PowerShell System.Speech" || bad "uses PowerShell System.Speech" "$(cat "$work/log.powershell.exe" 2>/dev/null)"

# 11. no engine
mkdir -p "$work/empty"
err="$(run "$work/empty" "hello" 2>&1 >/dev/null)"; code=$?
[ $code -eq 2 ] && echo "$err" | grep -q "no text-to-speech engine" && ok "no engine exits 2 with install hint" || bad "no engine exits 2 with install hint" "code $code: $err"

# 12. returns at once, speech continues in the background
fake espeak-ng "$work/b5" 1.5; rm -f "$work/log.espeak-ng"
t0=$(now_ms); run "$work/b5" "slow" >/dev/null; dt=$(( $(now_ms)-t0 ))
[ $dt -lt 1000 ] && ok "returns at once (${dt} ms)" || bad "returns at once" "${dt} ms"
waitlog "$work/log.espeak-ng" 1 && ok "speech still finishes after it returns" || bad "speech still finishes after it returns"

# 13. parallel calls queue: no overlap, all spoken
cat > "$work/b6-espeak" <<F
#!/bin/sh
start=\$(perl -MTime::HiRes=time -e 'printf "%d", time*1e9'); sleep 0.6; t="\$(cat)"
printf '%s %s %s\n' "\$start" "\$(perl -MTime::HiRes=time -e 'printf "%d", time*1e9')" "\$t" >> "$work/log.queue"
F
mkdir -p "$work/b6"; mv "$work/b6-espeak" "$work/b6/espeak-ng"; chmod +x "$work/b6/espeak-ng"; rm -f "$work/log.queue"
for i in 1 2 3 4; do run "$work/b6" "session $i" >/dev/null & done; wait
waitlog "$work/log.queue" 4 || true
lines=$(wc -l < "$work/log.queue" 2>/dev/null || echo 0)
overlap=$(sort -n "$work/log.queue" | awk 'NR>1 && $1 < prev_end {o=1} {prev_end=$2} END {print o+0}')
[ "$lines" -eq 4 ] && ok "four parallel calls all spoken" || bad "four parallel calls all spoken" "got $lines"
[ "$overlap" -eq 0 ] && ok "parallel calls never overlap" || bad "parallel calls never overlap" "$(cat "$work/log.queue")"
[ ! -e "$work/tmp/claude-say.lockfile" ] && ok "lock released afterwards" || bad "lock released afterwards"

# 14. stale lock (older than 2 minutes) is taken over
touch -t "$(ago5)" "$work/tmp/claude-say.lockfile"; rm -f "$work/log.espeak-ng"
run "$work/b1" "after stale lock" >/dev/null
waitlog "$work/log.espeak-ng" 1 && ok "takes over a stale lock" || bad "takes over a stale lock"

# 15. the lock holds the speaker's PID: a live one is waited for however old, a dead one is taken over
sleep 30 & live=$!
printf '%s\n' "$live" > "$work/tmp/claude-say.lockfile"; touch -t "$(ago5)" "$work/tmp/claude-say.lockfile"; rm -f "$work/log.espeak-ng"
run "$work/b1" "after a long reading" >/dev/null
sleep 1
[ ! -f "$work/log.espeak-ng" ] && ok "waits for a live speaker, even after minutes" || bad "waits for a live speaker, even after minutes"
kill "$live" 2>/dev/null; wait "$live" 2>/dev/null
waitlog "$work/log.espeak-ng" 1 && ok "speaks once that speaker is gone" || bad "speaks once that speaker is gone"
waitlog_gone() { for _ in $(seq 1 30); do [ ! -e "$1" ] && return 0; sleep 0.1; done; return 1; }
waitlog_gone "$work/tmp/claude-say.lockfile"

# 16. markdown for the ear: code blocks and tables announced, links keep their text, URLs and tags go
rm -f "$work/log.espeak-ng"
md=$'Voici le correctif :\n\n```bash\nrm -rf /tmp/x\necho done\n```\n\n| Fichier | État |\n|---|---|\n| a.sh | ok |\n\nVoir [la doc](https://example.com/doc) ou https://example.com/x.\n<br/>Les _sessions_v1_ restent.\n- un point\n> une citation'
run "$work/b1" "$md" >/dev/null
waitlog "$work/log.espeak-ng" 1; got="$(spoken "$work/log.espeak-ng")"
want="Voici le correctif : Bloc de code. Tableau. Voir la doc ou lien. Les sessions_v1 restent. un point. une citation"
[ "$got" = "$want" ] && ok "reads markdown for the ear" || bad "reads markdown for the ear" "got:  $got"$'\n'"       want: $want"

# 17. chut.sh: cuts the reading in progress and drops the queue
chut="$here/../plugins/siri/skills/chut/chut.sh"
cat > "$work/b7-espeak" <<F
#!/bin/sh
t="\$(cat)"; echo "start \$t" >> "$work/log.chut"; sleep 5; echo "end \$t" >> "$work/log.chut"
F
mkdir -p "$work/b7"; mv "$work/b7-espeak" "$work/b7/espeak-ng"; chmod +x "$work/b7/espeak-ng"; rm -f "$work/log.chut"
run "$work/b7" "first" >/dev/null
waitlog "$work/log.chut" 1
run "$work/b7" "second" >/dev/null; run "$work/b7" "third" >/dev/null
sleep 0.5
out="$(env -i HOME="$HOME" TMPDIR="$work/tmp" PATH="$sys" bash "$chut")"
[ "$out" = "chut: voix coupée." ] && ok "chut stops the voice in progress" || bad "chut stops the voice in progress" "$out"
waitlog_gone "$work/tmp/claude-say.lockfile" && ok "chut releases the lock" || bad "chut releases the lock"
sleep 1
[ "$(cat "$work/log.chut")" = "start first" ] && ok "chut drops the texts still in the queue" || bad "chut drops the texts still in the queue" "$(cat "$work/log.chut")"
rm -f "$work/log.espeak-ng"
run "$work/b1" "after chut" >/dev/null
waitlog "$work/log.espeak-ng" 1 && ok "speaks again after chut" || bad "speaks again after chut"
out="$(env -i HOME="$HOME" TMPDIR="$work/tmp" PATH="$sys" bash "$chut")"
[ "$out" = "chut: rien en cours de lecture." ] && ok "chut with nothing playing says so" || bad "chut with nothing playing says so" "$out"

# 18. the Stop hook reads the reply, and stays quiet once after /chut
hook="$here/../plugins/siri/hooks/read-aloud.sh"
jqdir="$(dirname "$(command -v jq)")"
runhook() { env -i HOME="$HOME" TMPDIR="$work/tmp" PATH="$work/b1:$jqdir:$sys" bash "$hook"; }
rm -f "$work/log.espeak-ng"
echo '{"hook_event_name":"Stop","last_assistant_message":"Tout est vert."}' | runhook
waitlog "$work/log.espeak-ng" 1 && [ "$(spoken "$work/log.espeak-ng")" = "Tout est vert." ] && ok "Stop hook reads last_assistant_message" || bad "Stop hook reads last_assistant_message" "$(cat "$work/log.espeak-ng" 2>/dev/null)"
env -i HOME="$HOME" TMPDIR="$work/tmp" PATH="$sys" bash "$chut" --skip-next-reply >/dev/null
rm -f "$work/log.espeak-ng"
echo '{"last_assistant_message":"Voix coupée."}' | runhook; sleep 0.5
[ ! -f "$work/log.espeak-ng" ] && ok "the reply to /chut is not read" || bad "the reply to /chut is not read" "$(cat "$work/log.espeak-ng")"
echo '{"last_assistant_message":"Suivante."}' | runhook
waitlog "$work/log.espeak-ng" 1 && ok "the next reply is read again" || bad "the next reply is read again"

# 19. /again: the hook keeps the reply, again.sh reads it again and mutes its own reply
again="$here/../plugins/siri/skills/again/again.sh"
runagain() { (cd "$1" && env -i HOME="$HOME" TMPDIR="$work/tmp" PATH="$work/b1:$sys" bash "$again"); }
mkdir -p "$work/projA" "$work/projB"
rm -f "$work/tmp"/claude-say.last-reply* "$work/log.espeak-ng"
out="$(runagain "$work/projA")"
[ "$out" = "again: aucune réponse à relire." ] && ok "again with no saved reply says so" || bad "again with no saved reply says so" "$out"
printf '{"cwd":"%s","last_assistant_message":"Réponse A."}' "$work/projA" | runhook
printf '{"cwd":"%s","last_assistant_message":"Réponse B."}' "$work/projB" | runhook
waitlog "$work/log.espeak-ng" 2 || bad "the hook reads both replies"
rm -f "$work/log.espeak-ng"
out="$(runagain "$work/projA")"
[ "$out" = "again: relecture lancée." ] && ok "again starts the reading" || bad "again starts the reading" "$out"
waitlog "$work/log.espeak-ng" 1 && [ "$(spoken "$work/log.espeak-ng")" = "Réponse A." ] && ok "again re-reads the reply of its own folder" || bad "again re-reads the reply of its own folder" "$(cat "$work/log.espeak-ng" 2>/dev/null)"
rm -f "$work/log.espeak-ng"
printf '{"cwd":"%s","last_assistant_message":"Relecture lancée."}' "$work/projA" | runhook; sleep 0.5
[ ! -f "$work/log.espeak-ng" ] && ok "the reply to /again is not read" || bad "the reply to /again is not read" "$(cat "$work/log.espeak-ng")"
mkdir -p "$work/projC"
out="$(runagain "$work/projC")"
waitlog "$work/log.espeak-ng" 1 && [ "$(spoken "$work/log.espeak-ng")" = "Réponse B." ] && ok "again falls back to the latest reply of any session" || bad "again falls back to the latest reply of any session" "$(cat "$work/log.espeak-ng" 2>/dev/null)"

echo
echo "$pass passed, $fail failed"
[ $fail -eq 0 ]
