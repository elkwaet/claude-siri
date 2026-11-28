---
name: again
description: Read the last reply aloud again. Use when the user types /again, or asks to hear the last message again ("relis", "relire", "répète", "redis la dernière réponse").
allowed-tools: Bash(bash ${CLAUDE_SKILL_DIR}/again.sh)
---

Résultat de la relecture : !`bash ${CLAUDE_SKILL_DIR}/again.sh`

Si la ligne ci-dessus ne contient pas de résultat commençant par « again: », lance toi-même :

```bash
bash ${CLAUDE_SKILL_DIR}/again.sh
```

Puis réponds en une seule phrase courte, sans autre action : « Relecture lancée. » ou « Aucune réponse à relire. », selon le résultat.
