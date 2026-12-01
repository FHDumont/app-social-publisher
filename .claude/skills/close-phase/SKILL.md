---
name: close-phase
description: "O fecho de uma fase do método. A skill execute a chama no fim da fase com modo \"fecha sozinha\"; o dono a chama dizendo \"fechar fase\" no chat de uma fase que parou para teste. Valida, abre o PR, espera o check CI, chama o revisor quando há código, pede o ok do dono só para caminho sensível não declarado, faz o merge, limpa branch e worktree e termina com a mensagem da fase e as estatísticas."
---

O fecho termina a fase sozinho (`docs/process-design.md` §6): o dono só responde o card do ok, quando o PR toca caminho sensível que a spec não declara. Nenhuma mensagem desta skill traz comando para o dono rodar.

Antes de tudo, veja se o PR da branch já está com merge: `gh pr list --head issue-<n> --state all --json number,state,url`. Com o PR `MERGED` (o dono fez o merge pelo GitHub e disse "fechar fase"), pule os §1 a §3 e vá direto ao §4: o `close-phase.sh pr` só procura PR aberto e abriria um segundo PR.

## 1. Abra o PR

Escreva o corpo do PR, em português, num arquivo fora do repositório (a pasta temporária da sessão):

- primeira linha: `Closes #<n>` e, separadas por vírgula, as outras issues que a spec diz que a fase fecha;
- o resumo da fase, etapa por etapa;
- "Diferente da spec", "Ficou de fora" e "Atritos do método", só as que têm conteúdo.

Rode, no worktree da fase, `.method/scripts/close-phase.sh pr <n> --title "<título>" --body-file <arquivo>`. Ele roda o `.github/validate-repo.sh` e só abre o PR se ela passar; no fim imprime o URL. Recusou pela validação: corrija numa etapa da fase, rode de novo, no máximo **duas voltas pela mesma causa**; na terceira, pare e relate ao dono. Recusou pela Policy (a saída do `ci-policy.sh`): corpo com assinatura de IA, corrija o arquivo do corpo e rode de novo; commit fora do padrão, pare e relate ao dono. Com o PR já aberto, rodar de novo só atualiza o corpo.

## 2. Check CI

Rode, no worktree, `.method/scripts/close-phase.sh checks <n>`. Ele espera o check `CI` do PR (§5.2) e sai:

- **0**, verde: siga para o portão.
- **1**, vermelho: a saída diz quais caixas falharam. Leia o log da caixa (`gh run view --log-failed`). Defeito da fase: corrija numa etapa, rode `close-phase.sh pr` de novo (ele empurra) e depois `checks`. Falha que não é do código (runner, rede): rode `.method/scripts/ci-rerun.sh <PR>`, que refaz só as caixas que falharam, e depois `checks`. No máximo **duas voltas pela mesma causa**; na terceira, pare e relate ao dono o que falha e o que você tentou.
- **3**, CI na fila sem nenhum runner self-hosted online, e o runner roda numa VM do bot de infra. Pedir o runner é infraestrutura, então não peça por conta própria: rode `.method/scripts/ask-bot.sh list` e ofereça um card de escolha (no desktop, `AskUserQuestion`) com as duas saídas, "Peço um runner ao bot de infra", que roda a skill `ask-bot` com o bot cujo papel cobre a infraestrutura, e "CI no GitHub", que roda a skill `ci-target`. Sem bot de infra no cadastro, o card traz só "CI no GitHub", com uma linha dizendo que falta o bot de infra no cadastro da máquina (skill `ask-bot`). Até a saída escolhida andar, pare com o PR aberto; com o runner online ou o destino trocado, rode `checks` de novo.

Enquanto espera atrás de outros jobs, ele imprime só "queued, behind N jobs": não repasse como problema.

## 3. Portão

Com o `CI` verde, rode, no worktree, `.method/scripts/close-phase.sh gate <n>`. Ele diz o que o merge ainda pede, para o commit atual da branch: `review: needed|not needed`, `verdict: approved|rejected|none` e uma linha `sensitive: <caminho>` para cada caminho sensível que a seção "Área sensível" da spec não declara. Sai:

- **5**, falta parecer aprovado: chame o agente `reviewer` com o número da issue e o do PR, e mais nada: nem resumo, nem o que mudou, nem o que você acha. Ele posta o parecer no PR e responde com o parecer, o URL e a rodada. Depois rode `gate` de novo.
  - Reprovou: leia o parecer pelo URL, corrija numa etapa da fase, rode `close-phase.sh pr` (ele empurra) e `checks`, e chame o `reviewer` de novo, do mesmo jeito.
  - Reprovou pela segunda vez no PR: pare com o PR aberto e relate ao dono, com o link e os motivos dos dois pareceres, e as duas saídas dele, uma frase cada: pedir outra correção neste chat, que volta ao §3 com o que ele disser; ou fazer o merge pelo GitHub, por cima do parecer, e dizer "fechar fase", que termina a limpeza e registra o aceite do dono no PR.
  - Respondeu `recusado`: o `close-phase.sh review` recusou o parecer porque o worktree da fase mudou ou a branch andou durante a revisão. Pare com o PR aberto e relate ao dono o que o script disse (os caminhos ou os dois commits), com o link do PR. Não restaure o worktree e não chame o `reviewer` de novo.
- **4**, caminho sensível não declarado: pergunte num card de escolha (no desktop, `AskUserQuestion`), com o link do PR, como link clicável e com o estado, e os caminhos `sensitive:` na pergunta: "O PR <link do PR> (aberto) toca caminhos sensíveis que a spec não declara: <caminhos>. Faço o merge?", opções "Sim" e "Não". "Não", ou qualquer outra resposta: pare com o PR aberto e diga em uma linha que ele fica aberto e que o dono diz "fechar fase" quando quiser fechar. Sem card disponível (celular, web), faça a mesma pergunta em texto e espere.
- **0**: siga para o merge sem card, também quando o dono disse "fechar fase". Com o parecer aprovado, leia-o pelo URL: a seção "Para o dono decidir", quando existe, vai para a mensagem final (§5, item 4).

O parecer vale para um commit: qualquer commit novo na branch, uma correção do CI por exemplo, pede nova revisão.

## 4. Merge

Leia o esforço desta sessão **pelo aplicativo** (no desktop, `get_session` com `self`) e rode, no worktree, `.method/scripts/close-phase.sh merge <n> --effort <esforço>`, com `--owner-ok` só depois do "Sim" do card. Sem ferramenta que informe o esforço, rode sem `--effort`: nunca chute. Ele recusa o merge com o `CI` que não está verde, com código sem parecer aprovado do commit atual e com caminho sensível não declarado sem `--owner-ok`; faz o merge por rebase, confere `MERGED`, derruba o lab que estiver no worktree e o remove (com o `down` falhando o worktree fica, e o aviso diz o que corrigir e o `.method/scripts/lab.sh down <n>` que o dono roda), atualiza a `main` do checkout principal, apaga as branches, fecha a issue se ficou aberta, posta no PR o comentário do aceite do dono quando ele fez o merge pelo GitHub sem parecer aprovado, posta no PR o comentário de tokens, uma linha por agente com o modelo e o esforço de cada um, e imprime as estatísticas.

O worktree deixa de existir: daqui em diante, qualquer comando roda no checkout principal. Saída com `warning:` (status 1): o merge já entrou, e o aviso diz o que não foi limpo; leve-o para a mensagem final. Erro antes do merge: pare e relate ao dono.

## 5. Mensagem final

Antes da mensagem, só num adotante (no template, `.method/scripts/template-issue.sh list` diz que este repositório é o template e para aqui), aplique a barra do `docs/process-design.md` §9.3 a cada atrito da fase: passa quem custou caro à fase, vai atingir todo adotante ou não tem contorno local. Nenhum passou: nada a fazer. Os que passaram vão juntos para **uma issue só** no template:

- rode `template-issue.sh list`; se uma issue aberta já trata do assunto, escreva o caso num arquivo fora do repositório e rode `template-issue.sh comment <issue> --body-file <arquivo>`;
- senão, `template-issue.sh open --phase <n>` com as opções do `open-issue.sh` (tipo, título e as seções do template do tipo).

O que fica abaixo da barra é só a linha em "Atritos do método". A issue, aberta ou comentada, entra na mensagem como link, com o estado.

1. O que foi feito, etapa por etapa, com os commits.
2. "Diferente da spec", "Ficou de fora" e "Atritos do método", só as que têm conteúdo.
3. O link do PR com o estado ("com merge") e o de cada issue citada, cada um com o seu estado; nunca `#<n>` solto. As estatísticas do `merge`, uma por linha: PR, commits, arquivos e linhas, testes, tempo da fase e uma linha de tokens por agente. Sempre em português, com vírgula nos decimais e com os rótulos traduzidos (PR, Commits, Arquivos e linhas, Testes, Tempo da fase, Fases restantes; o agente `fase` é a fase, e o esforço vem depois do modelo; `not available` é "não disponível"), como em `Tempo da fase: 1h 5m (trabalho 50m, espera pelo dono 15m)` e `Tokens fase claude-opus-5-5 · high: 2,7M (entrada 58, escrita de cache 73,8k, leitura de cache 2,6M, saída 12,2k)` e `Tokens reviewer claude-opus-5-5 · high: 310k (entrada 12, escrita de cache 20k, leitura de cache 290k, saída 1,1k)`. A saída do script vem em inglês e com ponto: traduza, não copie.
4. Uma linha: o que o dono decide (um aviso do `merge`, ou cada item da seção "Para o dono decidir" do parecer aprovado), ou que não há nada a fazer.
5. O fim, pela linha `Remaining phases` (as fases abertas do `integrate.sh status`, menos esta):
   - **Com outras abertas**: termine com "fase fechada; faltam #x e #y", cada fase como link da issue, com o estado.
   - **`none`, a última**: termine com "todas as fases acabaram", mande uma notificação ao dono (no desktop, `PushNotification`) e pergunte num card de escolha (no desktop, `AskUserQuestion`) "Integrar agora?", opções "Sim" e "Não". "Sim": chame a skill `integrate`. "Não", ou qualquer outra resposta: diga em uma linha que o dono diz "integrar" em qualquer chat quando quiser. Sem card (celular, web), faça a mesma pergunta em texto e espere.
   - **`not available`**: diga que não foi possível saber se faltam fases, e que o dono diz "integrar" quando todas acabarem; o próprio integrar recusa enquanto houver fase aberta.

Nunca traga comando para o dono rodar.
