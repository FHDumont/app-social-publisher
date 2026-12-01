---
name: integrate
description: "O fim de um grupo de fases do método. Use quando o dono disser \"integrar\", em qualquer chat, ou responder sim ao card \"Integrar agora?\" da última fase. Recusa enquanto houver fase aberta; senão remove os worktrees que sobraram, faz o build e o deploy do que está na main, uma vez, e arquiva os chats que este chat abriu."
---

Integrar é o fim do grupo (`docs/process-design.md` §7): build e deploy do que está na `main`, uma vez. Nenhuma fase faz isso; só esta skill.

## 1. Rode o script

Rode `.method/scripts/integrate.sh run`, de qualquer pasta do repositório. Ele sai:

- **1, com fase aberta**: não integrou nada. Mostre ao dono cada fase aberta da lista, a issue como link com o estado e o motivo traduzido (spec aprovada, PR aberto, worktree na máquina), e pare: o dono diz "integrar" de novo quando elas fecharem.
- **0**: diga ao dono, em português, o que ele fez: os worktrees removidos, e o build e o deploy (no template, a tag e o link da versão), ou que não há `scripts/deploy.sh` e o build e o deploy ficaram de fora.
- **1, com `warning:`**: o deploy rodou e o aviso diz o worktree que não saiu; leve-o para a mensagem final.
- **1, com `scripts/deploy.sh failed`**: o deploy falhou; mostre o fim da saída e pare. Não rode de novo sem o dono.

## 2. Arquive os chats

Só depois da saída 0 (ou do `warning:`) e só com a ferramenta de arquivar chats (no desktop, `archive_session`):

- Arquive **só os chats que este chat abriu**, pelos ids que ele tem: `list_sessions` com `linked: true`. Nunca procure chats pela pasta nem pelo título: o chat de fase nasce no checkout principal, não em `.worktrees/issue-<n>`, e a pasta pega chats que não são do grupo.
- Os chats das fases do grupo que este chat não abriu (as que o dono abriu, ou o próprio chat da última fase) ficam para o dono: diga quais, pelo número da fase, com a issue como link e o estado.

Sem ferramenta de arquivar (celular, web), diga ao dono que os chats das fases ficam para ele arquivar, pelo número da fase.

## 3. Mensagem final

O que o script fez, os chats arquivados e os que ficaram, e uma linha com o que o dono faz agora (arquivar os chats que ficaram, ou nada). Nunca traga comando para o dono rodar.
