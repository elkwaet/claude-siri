#!/usr/bin/env bash
# Relire à voix haute la dernière réponse lue par le hook Stop (read-aloud.sh l'a gardée dans $TMPDIR).
#   again.sh    coupe la voix en cours, puis relit la dernière réponse de ce dossier de travail
# Sans copie pour ce dossier, relit la dernière réponse toutes sessions confondues.
# Comme /shut, laisse muette la réponse à /again, pour qu'elle ne remplace pas le texte gardé.
set -u
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
dir="${TMPDIR:-/tmp}"

key="$(pwd -P | tr -d '\n' | cksum | cut -d' ' -f1)"
file="$dir/claude-say.last-reply.$key"
[ -s "$file" ] || file="$dir/claude-say.last-reply"
if [ ! -s "$file" ]; then
  echo "again: aucune réponse à relire."
  exit 0
fi

bash "$here/../shut/shut.sh" --skip-next-reply >/dev/null
nohup bash "$here/../say/speak.sh" < "$file" >/dev/null 2>&1 &
echo "again: relecture lancée."
