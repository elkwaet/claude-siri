# Changelog

Format inspiré de [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/). Le projet est un fork MIT de [heardlabs/claude-code-tts](https://github.com/heardlabs/claude-code-tts).

## [Non publié]

### Modifié
- Commande `/chut` renommée `/shut` (`/siri:shut`) : le script devient `shut.sh` et `scripts/claude-siri-chut` devient `scripts/claude-siri-shut`. Le message affiché commence maintenant par « shut: ». Si tu utilises le script avec un raccourci clavier, recopie-le sous son nouveau nom (section du README).
- README : section « Avant de commencer (macOS) » avec deux captures d'écran, pour régler la voix système et le débit dans Contenu énoncé.

## [2.1.0] - 2026-11-28

### Ajouté
- `scripts/claude-siri-chut` : script à copier dans `~/.local/bin`, pour un raccourci clavier qui coupe la voix quelle que soit la version du plugin installée (section du README).
- Commande `/again` (`/siri:again`) : relit à voix haute la dernière réponse. Le hook `Stop` garde la réponse dans `$TMPDIR` (une copie par dossier de travail, plus une copie globale en secours). La réponse à `/again` n'est pas lue.
- `CHANGELOG.md`.

### Modifié
- README : la commande `/again` rejoint les commandes du plugin.

## [2.0.0] - 2026-11-28

### Ajouté
- Plugin `siri` (marketplace `claude-siri`) : le plugin déclare lui-même son hook `Stop`, sans rien ajouter à `~/.claude/settings.json`.
- Commande `/chut` : coupe la voix et vide la file d'attente. La réponse à `/chut` n'est pas lue.
- Texte préparé pour l'oreille : blocs de code et tableaux annoncés, liens réduits à leur texte, balises et marques Markdown retirées.

### Modifié
- Limite de lecture portée à 10 000 caractères (`SAY_MAX_CHARS`, `0` = aucune limite), avec coupure en fin de phrase.
- File d'attente par verrou à PID : une lecture longue n'est plus coupée par une autre session.
- README en français.
