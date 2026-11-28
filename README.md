# Plugin claude-siri, lecture vocale des réponses claude-code dans le terminal

Claude Code lit ses réponses à voix haute, avec la voix du système. Le projet est pensé pour qui a du mal à lire les petits caractères du terminal.

Le plugin `siri` apporte quatre choses :

| Élément | Ce qu'il fait |
|---|---|
| Hook `Stop` | Lit chaque réponse finale de Claude Code dès qu'elle arrive. |
| `/say` | Dit un court résumé parlé : contexte, résultat, prochaine action et qui la fait. |
| `/shut` | Coupe la voix tout de suite et vide la file d'attente. |
| `/again` | Relit à voix haute la dernière réponse (celle de ce dossier de travail, sinon la dernière toutes sessions confondues). |

Pas de clé d'API, pas de compte. Le projet est un fork de [heardlabs/claude-code-tts](https://github.com/heardlabs/claude-code-tts), sous licence MIT (voir [LICENSE](LICENSE)).

## Installation (plugin)

```bash
claude plugin marketplace add elkwaet/claude-siri
claude plugin install siri@claude-siri
```

Il faut `jq` (sur macOS : `brew install jq`), car le hook s'en sert pour lire la réponse.

Le plugin déclare lui-même son hook `Stop` : il n'y a rien à ajouter dans `~/.claude/settings.json`. Pour vérifier, tape `/hooks` dans Claude Code : un seul hook de lecture doit apparaître.

> Une seule voix à la fois. Si tu as déjà un hook de lecture ajouté à la main, ou le plugin d'origine `say@heard-say`, retire-le avant : sinon chaque réponse est lue deux fois.

## Avant de commencer (macOS) : choisir ta voix et ton débit

Le plugin ne choisit ni la voix ni le débit : il lit avec ceux du système. Règle-les une fois dans **Réglages Système > Accessibilité > Contenu énoncé** (*Spoken Content*) :

1. Choisis ta **voix système** (*System voice*), par exemple une voix Siri, dans la langue voulue.
2. Clique sur le bouton **ⓘ** à droite de la voix pour régler le **débit** (*Rate*), ainsi que la hauteur (*Pitch*) et le volume. Le bouton ▶ permet d'écouter le résultat.

![Réglages Système, Accessibilité, Contenu énoncé : choix de la voix système](docs/images/macos-contenu-enonce-voix.webp)

![Contenu énoncé : réglage du débit, de la hauteur et du volume de la voix](docs/images/macos-contenu-enonce-debit.webp)

## Ce que tu entends

- **La voix et le débit du système**, ceux que tu as réglés ci-dessus. Sur macOS, `say` sans option reprend la voix système. Tu peux forcer une voix avec `SAY_VOICE` et un débit avec `SAY_RATE`.
- **Jusqu'à 10 000 caractères**, soit environ neuf à dix minutes de lecture. Un texte plus long est coupé en fin de phrase, puis la voix dit « La suite est à l'écran ».
- **Un texte préparé pour l'oreille :**
  - les blocs de code sont annoncés « Bloc de code » au lieu d'être lus ;
  - les tableaux sont annoncés « Tableau » ;
  - un lien ne garde que son texte, une URL seule devient « lien » ;
  - les balises HTML et les marques Markdown disparaissent ;
  - chaque ligne se termine comme une phrase, pour que la voix marque une pause.
- **Une file d'attente.** Quand plusieurs sessions parlent en même temps, elles attendent leur tour au lieu de se couper la parole. Une lecture longue n'est jamais interrompue par une autre session.

## Couper la voix

- Dans Claude Code : `/shut`. La lecture en cours s'arrête, les textes en attente sont abandonnés, et la réponse à `/shut` n'est pas lue.
- En dehors de Claude Code, par exemple depuis un raccourci clavier : le chemin du plugin contient son numéro de version, il change donc à chaque mise à jour. Le script `scripts/claude-siri-shut` retrouve tout seul la version installée. Copie-le une fois :

  ```bash
  mkdir -p ~/.local/bin
  cp scripts/claude-siri-shut ~/.local/bin/ && chmod +x ~/.local/bin/claude-siri-shut
  ```

  Puis, dans Raccourcis.app, crée un raccourci avec l'action « Exécuter un script shell » qui lance `bash "$HOME/.local/bin/claude-siri-shut"`, active « Utiliser comme service » et associe-lui une combinaison de touches dans Réglages Système > Clavier > Raccourcis clavier > Services (évite Option + Échap, déjà pris par « Énoncer la sélection »).

## Réglages

| Variable | Rôle | Défaut |
|---|---|---|
| `SAY_MAX_CHARS` | Longueur maximale lue, en caractères. `0` = aucune limite. | `10000` |
| `SAY_VOICE` | Nom de la voix (`say -v '?'` les liste sur macOS). | voix du système |
| `SAY_RATE` | Débit, en mots par minute. | débit du système |

## /say : un résumé parlé au lieu de tout lire

`/say` fait écrire à l'agent un résumé pour l'oreille, toujours en trois parties : le contexte, le résultat, puis la prochaine action et qui la fait. Quand c'est à toi de décider, il donne les options, ce qui les distingue et sa recommandation.

| Commande | Longueur |
|---|---|
| `/say short` | 15 mots au plus (20 pour une décision) |
| `/say` | 35 mots au plus (50 si tu dois décider) |
| `/say long` | 80 mots au plus |
| `/say <texte>` | Lit ton texte tel quel |

## Moteurs de voix

| Système | Moteur | À installer |
|---|---|---|
| macOS | `say` | Rien |
| Linux | `spd-say`, `espeak-ng` ou `espeak` | `sudo apt install espeak-ng` |
| Windows, WSL | PowerShell System.Speech | Rien |

## Sans le plugin : install.sh

`install.sh` installe le skill `/say` dans `~/.claude/skills/say`. Il ajoute aussi un hook `Stop` dans `~/.claude/settings.json`, et sauvegarde ce fichier avant de le modifier. Ce mode ne fournit pas `/shut`, et il ne faut pas l'utiliser en même temps que le plugin.

```bash
bash install.sh               # installer ou mettre à jour
bash install.sh --no-hook     # le skill seul, sans lecture automatique
bash install.sh --uninstall   # retirer uniquement ce que le script a ajouté
```

## Tests

- `bash tests/speak.test.sh` : 34 vérifications de `speak.sh`, de `shut.sh` et du hook, avec de fausses voix, donc sans aucun son. Elles couvrent la limite de longueur, le comptage des caractères accentués, le nettoyage du Markdown, la file d'attente, le verrou et `/shut`.
- `bash tests/install.test.sh` : 23 vérifications d'`install.sh`.
- `node tests/eval/run.mjs` : la qualité des résumés de `/say`. Ce test lance de vraies sessions Claude Code et a besoin de la commande `claude`.

Avant chaque contribution, lance aussi `shellcheck install.sh tests/*.sh plugins/siri/skills/*/*.sh plugins/siri/hooks/*.sh scripts/claude-siri-shut`.

## Origine et licence

Ce dépôt est un fork de [heardlabs/claude-code-tts](https://github.com/heardlabs/claude-code-tts), de Heard, sous licence MIT. Le fichier [LICENSE](LICENSE) et le copyright de Heard sont conservés, comme la licence l'exige.
