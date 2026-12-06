# Decisões de arquitetura

Uma linha por ADR, na ordem do número. O texto de cada um está em `docs/adr/ADR-NNN.md`, na forma de `.method/templates/adr.md`.

Só é ADR o que muda contrato entre partes, muda schema de forma estrutural, troca dependência ou padrão transversal, ou custa mais de uma fase para reverter. O resto é regra `R-NNN` em `docs/reference/`. Na dúvida, é regra (`docs/process-design.md` §11.2).

Forma de cada linha:

```
- [ADR-NNN](ADR-NNN.md): título. Status.
```

## ADRs

- [APP-ADR-004](APP-ADR-004.md): persistência da fila em SQLite (Drizzle + better-sqlite3). Accepted.
