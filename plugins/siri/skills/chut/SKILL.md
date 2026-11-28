---
name: chut
description: Stop the voice at once. Cuts the reply being read aloud and drops every text still waiting to be read. Use when the user types /chut, or asks to stop, silence or cut the voice ("chut", "tais-toi", "stop la voix", "arrête de lire").
allowed-tools: Bash(bash ${CLAUDE_SKILL_DIR}/chut.sh *)
---

Résultat de l'arrêt : !`bash ${CLAUDE_SKILL_DIR}/chut.sh --skip-next-reply`

Si la ligne ci-dessus ne contient pas de résultat commençant par « chut: », lance toi-même :

```bash
bash ${CLAUDE_SKILL_DIR}/chut.sh --skip-next-reply
```

Puis réponds en une seule phrase courte, sans autre action : « Voix coupée. » ou « Rien n'était en cours de lecture. », selon le résultat.
