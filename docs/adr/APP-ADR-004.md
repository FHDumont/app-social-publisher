# APP-ADR-004 — Persistência da fila em SQLite (Drizzle + better-sqlite3)

- **Status:** accepted
- **Data:** 2026-12-06
- **Fase:** F-persistência (issue #2)

## Contexto

A inbox do servidor (APP-ADR-002) vivia só em memória e sumia no restart (D-005).
O banco ainda não estava definido (D-006). A fase 2/12 pede gravar posts, canais,
estados e resultados em SQLite, com idempotência por `deliveryId`, e testes de
repositório no CI. Um único processo e um volume; sem Postgres, Redis ou Temporal.

## Decisão

**SQLite em arquivo**, com **Drizzle ORM** e **better-sqlite3**, atrás de um
repositório em `src/io/publisher-repository.ts`. O schema cobre `posts`
(`content` v1 em JSON, estado, `receivedAt`, `rejected`), `channel_results`,
`channels` e `inbox_errors`.

O `POST /mc/callback` e o `GET /mc/inbox` passam a ler e gravar nesse
repositório. Um segundo `save` com o mesmo `deliveryId` é no-op (duplicata).
O caminho do arquivo vem de `SQLITE_PATH` ou, por padrão, `data/publisher.sqlite`.

A jornada mock no browser (React Context) continua dona do estado de UI local
(aprovar, recusar, resultados do `MockPublisher` client-side), como no
APP-ADR-002; esta fase não move a orquestração de publicação para o servidor.

## Alternativas consideradas

- **Postgres ou Redis** — fora do escopo (um processo, um volume, meta de peso).
- **sql.js / `node:sqlite` sem Drizzle** — equivalentes possíveis, mas o cartão
  já aponta Drizzle + better-sqlite3; o driver nativo do Node fica de reserva
  se o addon não tiver prebuild no runner.
- **Mover a inbox inteira para o servidor já nesta fase** — redesenho da UI e
  da publicação client-side; fica para quando o agendador (fase 4) precisar de
  claim atômico no banco.

## Consequências

A fila recebida do MC sobrevive a restart. Os testes abrem o mesmo arquivo
depois de fechar a conexão para simular a queda do processo.

Custos / trade-offs aceitos:

- O estado editado só no browser ainda some no reload da aba, até haver API de
  escrita de volta ao repositório.
- `better-sqlite3` é um addon nativo; o `next.config` o declara em
  `serverExternalPackages`. O repositório é server-only.
