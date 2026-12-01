---
name: ask-bot
description: "Pergunta a um bot de fora do repositório numa issue e espera a resposta. Use quando um chat precisar de um bot (\"pergunta ao bot\", dúvida de uma área que um bot cobre) ou quando o dono pedir para juntar as chaves antigas dos bots no cadastro da máquina. Tudo pelo .method/scripts/ask-bot.sh e pelo migrate-bots.sh; o agente nunca lê a chave."
---

Os bots ficam num cadastro único da máquina, `$DUMONTECH_HOME/shared/bots.env` (`docs/process-design.md` §10). O agente nunca abre esse arquivo nem um `.env`, nem imprime a chave ou a URL: só os scripts as usam. O formato está em `.method/scripts/ask-bot.sh --help`.

## 1. Escolha o bot

Rode `.method/scripts/ask-bot.sh list`: uma linha por bot, com slug, nome e papel. Escolha pelo papel. Nenhum bot cobre a dúvida: não pergunte, e siga ou pergunte ao dono. Sem cadastro, ou cadastro recusado por não ser 600, repasse a mensagem do script ao dono em uma linha e pare a pergunta.

## 2. Pergunte

Rode `.method/scripts/ask-bot.sh ask <slug> <issue> "<pergunta>"`, na issue da fase (ou na que o dono disser), com a pergunta em português e completa: o bot só lê o comentário. Rode em segundo plano, porque a espera vai até 15 min (`--timeout` muda). O script abre o comentário com um cabeçalho em negrito que diz quem pergunta; numa branch `issue-<n>` o remetente é "da fase #n", e em qualquer outra é "de um chat de <owner/repo>". O chat de planejamento passa `--from "do planejamento"`; outro remetente é `--from "<do|da|de> ..."`, sempre com a preposição, ou o script recusa. A saída com código 0 traz a resposta: use-a e siga.

## 3. Na falha

- **Código 4**, o webhook falhou nas 3 tentativas: a pergunta já está na issue. Rode uma vez o comando `retry` que o script imprimiu, sem postar outra pergunta. Falhou de novo: diga ao dono em uma linha que o bot não foi avisado e siga sem a resposta.
- **Código 3**, a espera acabou sem resposta: rode uma vez o comando `wait` que o script imprimiu. De novo sem resposta: diga ao dono em uma linha e siga sem ela.
- **Código 1**: repasse a mensagem do script em uma linha.

Nunca poste a pergunta à mão com `gh`: sem o script, o bot não é chamado.

## 4. Migração das chaves antigas

Só quando o dono pedir. Rode `.method/scripts/migrate-bots.sh`, sem `--write`, e mostre a saída: por bot, os arquivos e `same` ou `DIFFERENT`, nunca os valores. Com algum `DIFFERENT`, pare: o dono iguala as cópias e pede de novo. Com tudo `same`, pergunte num card de sim ou não (no desktop, `AskUserQuestion`; sem card, em texto, e espere) se grava o cadastro. Só com "sim" rode `.method/scripts/migrate-bots.sh --write` e repita o que o script diz que falta preencher (o papel de cada bot, que o dono escreve no cadastro).
