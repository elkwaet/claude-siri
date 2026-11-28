---
name: shut
description: Stop the voice at once. Cuts the reply being read aloud and drops every text still waiting to be read. Use when the user types /shut, or asks to stop, silence or cut the voice ("shut", "chut", "tais-toi", "stop la voix", "arrête de lire").
allowed-tools: Bash(bash ${CLAUDE_SKILL_DIR}/shut.sh *)
---

Résultat de l'arrêt : !`bash ${CLAUDE_SKILL_DIR}/shut.sh --skip-next-reply`

Si la ligne ci-dessus ne contient pas de résultat commençant par « shut: », lance toi-même :

```bash
bash ${CLAUDE_SKILL_DIR}/shut.sh --skip-next-reply
```

Puis réponds en une seule phrase courte, sans autre action : « Voix coupée. » ou « Rien n'était en cours de lecture. », selon le résultat.
