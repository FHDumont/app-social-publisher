---
name: ci-target
description: "Troca onde o CI roda. Use quando o dono disser \"CI no GitHub\" ou \"CI local\", em qualquer chat. Muda a variável CI_RUNS_ON do repositório por script."
---

O destino do CI vem da variável do repositório `CI_RUNS_ON`. Sem ela, repositório privado roda no runner self-hosted, numa VM do bot de infra, e público no runner do GitHub.

## 1. Troque

- "CI no GitHub": rode `.method/scripts/ci-target.sh github`.
- "CI local": rode `.method/scripts/ci-target.sh local`. O script recusa em repositório público, porque um PR de fora rodaria código no runner do dono; repasse a recusa em uma linha.

## 2. Mensagem final

Uma linha com o destino que ficou (a saída do script). Com "CI local", outra linha: o CI só anda com um runner online na VM que o bot de infra cria para o repositório, nunca na máquina de trabalho do dono; sem ele, peça o runner pela skill `ask-bot`, com o ok do dono. Com o runner online, um PR que esperava na fila anda sozinho. Com o destino trocado, o run parado na fila não muda de runner: o chat da fase o cancela (`gh run cancel <id>`), roda `.method/scripts/ci-rerun.sh <PR>` e depois `close-phase.sh checks` de novo.
