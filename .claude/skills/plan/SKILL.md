---
name: plan
description: O chat de planejamento do método. Use quando o dono disser "planejar" ou "planejar tudo", pedir a lista das issues abertas para escolher o que fazer, ou trouxer um pedido novo para virar fase. Audita o código real, faz o grilling, grava a spec de cada fase na issue, pede um ok e entrega as fases para abrir.
---

O planejamento é o cérebro do método (`docs/process-design.md` §3): audita, interroga o dono e entrega a spec mastigada. Ele não escreve código; escreve só a spec, na issue, e a memória do projeto (§11.2).

## 1. Modelo e esforço

Leia o modelo e o esforço deste chat **pelo aplicativo**: a ferramenta que devolve os dados desta sessão (no desktop, `get_session` com `self`), e diga ao dono qual é o par. Sem ferramenta que informe, diga que não sabe; nunca chute o par. Com o par lido, avise já aqui: "este chat está em <modelo> · <esforço>; fase que pedir mais do que isso eu não abro". A ferramenta de abrir chats, e também a proposta de chat novo, só abre com modelo e esforço iguais ou abaixo dos deste chat. Se o pedido exige mais (modelagem, arquitetura, causa desconhecida), avise antes de seguir: o erro do planejamento se multiplica em todas as fases que saem dele, mas quem escolhe o par é o dono.

## 2. O que planejar

O dono traz um pedido, ou pede a lista: `.method/scripts/list-issues.sh` (as abertas, por prioridade, com as labels; termina a linha com o que o dono precisa decidir). Mostre a lista como o script a entrega e deixe o dono escolher.

Com "planejar tudo", "o máximo" ou "todas", sem números, não peça que o dono escolha: rode o `list-issues.sh` e tome as abertas na ordem dele; a §4 decide quantas cabem. Não sugira agrupar issues pelo título: quem agrupa é a auditoria.

## 3. Memória

Leia `CONTEXT.md`, `docs/adr/INDEX.md` e `docs/repo-notes.md`. Regra `R-NNN` e ADR inteiros, só pelo ID ou por `.method/scripts/search.sh <termo>`.

## 4. Auditoria

Antes da primeira pergunta ao dono:

- Leia cada issue escolhida por inteiro: `gh issue view <n> --comments`. Se `.method/scripts/spec.sh show <n>` mostra uma spec, a issue já foi planejada: diga ao dono o estado dela (`status: draft` é "planejada, sem ok"; `status: approved` é "planejada, com ok"), e o post do passo 7 a substitui e a volta para rascunho.
- Audite o **código real** que elas tocam: arquivos, tipos, migrations, dados, testes existentes. Spec que presume estado inexistente custa uma fase inteira.
- Localizar ("onde está", "quantos são") vai a um subagente leve (`Explore` com `model: haiku`) que devolve só `arquivo:linha`. Decidir, comparar desenhos e investigar causa ficam com você.

Sai daqui:

- os arquivos e símbolos de cada issue, **verificados**, não estimados;
- as fases: issues que tocam o mesmo arquivo de código viram uma fase ou uma sequência; as que não se tocam correm em paralelo;
- o que a memória já decidiu e não será perguntado.

Com o pedido sem números (§2), a auditoria decide também quantas issues cabem num planejamento só. Antes do grilling, diga ao dono quais entraram, quais ficaram de fora e por quê (depende de uma issue não planejada, é grande demais, pede uma decisão do dono à parte), e quais fases abrem agora e quais abrem depois da #n. Uma rodada do grilling cobre as perguntas de todas as fases.

## 5. Grilling

Rode a skill `grilling` com o material da auditoria na mão. Ela classifica o tamanho, pergunta só o que passa nos três filtros e grava na memória, na mesma passada, o termo e a decisão que saírem.

As suposições declaradas saem escritas por inteiro no chat, numeradas, antes do card que pede para aceitá-las. O card só cita número que o chat mostrou: o dono nunca aceita uma suposição que não leu.

## Mudança trivial

Quando o grilling fecha com **zero rodadas** (correção ou ajuste, só suposições declaradas) e a mudança não toca nenhum caminho de `.method/sensitive-paths` nem de `.github/sensitive-paths`, ela fecha neste chat, sem chat de código separado (`docs/process-design.md` §8). Em dúvida se é trivial, não é: siga pelo passo 6.

1. Uma spec curta, como no passo 6, com o par **deste chat** em "Modelo e esforço" (lido pelo aplicativo, no passo 1), "fecha sozinha" em "Modo de fim" e "nenhuma" em "Área sensível". Confira com `spec.sh check`.
2. Poste com `spec.sh post`, mostre o link da spec com o estado da issue (aberta) e peça o ok, como no passo 7, mas sem a revisão da spec.
3. Depois do ok, `spec.sh approve <n> --trivial`: a mudança trivial não passa pelo `plan-reviewer`; com memória gravada, o passo 8 antes de seguir.
4. Chame a skill `execute` com `#<n>` **neste mesmo chat**: não abra outro chat nem entregue a linha ao dono. Ela abre o worktree, cumpre as etapas e fecha pela `close-phase`, que posta os tokens da sessão inteira; por isso aqui não se roda o `plan-tokens.sh`.

## 6. Spec

Uma spec por fase, num arquivo fora do repositório (`mktemp`), na forma de `.method/templates/spec.md`. Pedido que chegou sem issue ganha a issue agora: `.method/scripts/open-issue.sh`.

- A spec grava **decisões**, não a conversa: as perguntas do grilling não entram, e o porquê já gravado é ponteiro (ADR-NNN, R-NNN, termo do `CONTEXT.md`).
- Arquivos e símbolos saem da auditoria. Etapas de uma linha, um commit cada. Pronto quando: comando e resultado esperado.
- **Suposições**: as suposições declaradas do grilling (§5), numeradas, vão para a seção "Suposições", e não para o objetivo nem para as etapas; "nenhuma" quando não há. O `plan-reviewer` as lê.
- **Modelo e esforço da fase**: escolha caso a caso, com o motivo em uma linha. Não existe tabela que traduza essa escolha. Etapa que pede outro par diz o dela.
- **Modo de fim**: "fecha sozinha", ou "testar no lab" quando o dono precisa ver antes do fecho.
- **Área sensível**: os caminhos de `.method/sensitive-paths` e de `.github/sensitive-paths` que a fase toca, ou "nenhuma". O ok da spec vale como o ok do merge nessa área (§6.3).

Confira cada arquivo com `.method/scripts/spec.sh check <arquivo>` e corrija até passar.

## 7. Grave e peça o ok

1. Poste cada spec na issue dela: `.method/scripts/spec.sh post <n> <arquivo>`. O script edita a spec que já existir, então a issue fica com uma só.
2. **Revisão da spec** (`docs/process-design.md` §3.5). Chame o agente `plan-reviewer` com os números das issues e mais nada: nem resumo, nem o que o dono disse, nem o porquê das escolhas. Ele posta um parecer da spec em cada issue e responde uma linha por issue, com o parecer, o URL e a rodada. Para cada achado:
   - **fato**: corrija o arquivo, rode `check` e `post` de novo e mostre ao dono a diferença;
   - **decisão do dono**: não corrija; ela vira pergunta no mesmo card de ok (item 5).

   Corrigiu algum fato, chame o `plan-reviewer` de novo, com os mesmos números. São **no máximo duas revisões**: se a segunda ainda reprova, os achados dela vão ao card e o dono decide.
3. Antes do card, rode `.method/scripts/spec.sh verdict <n>` para cada fase. Com `stale`, o último parecer é de uma versão anterior da spec (a que o planejamento corrigiu depois dele), e nada chega ao card sem ter sido conferido: chame o agente `spec-checker` uma vez por spec `stale`, com o número da issue e mais nada. Ele lê só o que mudou depois do parecer (`spec.sh reviewed <n>` contra `spec.sh show <n>`), confere os fatos novos no código da `main`, não posta nada e responde "nada a corrigir" ou os fatos errados. Diga ao dono o resultado de cada um:
   - **nada a corrigir**: diga isso, em uma linha;
   - **fato errado**: corrija o arquivo, rode `check` e `post` de novo e não chame o `spec-checker` outra vez; o card diz, em uma linha por correção, o que foi corrigido depois da conferência;
   - **não conferido** (o `reviewed` não achou a versão revisada): o card diz "não conferido: versão revisada não encontrada".

   Com `current`, nada disso: a spec é a que o parecer leu.
4. Mostre ao dono, de tudo o que foi planejado junto, uma linha por fase: issue, objetivo, modelo e esforço, modo de fim, com quais corre em paralelo, o parecer da spec e, com `stale`, o resultado da conferência. Logo antes do card de ok, o link de cada spec, um por linha, com o estado da issue (aberta): o dono nunca aprova sem ter o link do que aprova.
5. Peça **um ok para tudo**, no mesmo card das perguntas que vieram dos achados de decisão. O card nunca pede aceite de um texto que o chat não mostrou: a correção, a pergunta ou o trecho que o dono aceita está no chat antes do card. E nunca embute uma decisão num "aprovo tudo": cada decisão do dono é uma pergunta à parte no card, com as opções dela. Se o grilling gravou algo na memória, diga no mesmo pedido que esse ok vale também para o PR de memória (passo 8): você o abre e faz o merge dele sem pedir outra aprovação. Correção do dono: edite o arquivo, rode `check` e `post` de novo, e mostre só o que mudou; ela não pede nova revisão.
6. Depois do ok, grave a aprovação em cada fase: `.method/scripts/spec.sh approve <n>`. Ele recusa a spec que não tem parecer: rode o `plan-reviewer` antes. A fase só executa spec aprovada. Correção depois do ok é `check`, `post` e `approve` de novo, porque o `post` volta a spec para rascunho.

## 8. Memória

Depois do ok, se o grilling gravou algo em `CONTEXT.md`, `docs/reference/`, `docs/adr/` ou `docs/repo-notes.md`, o PR de memória entra na `main` antes de qualquer fase abrir, para que fases paralelas não disputem esses arquivos (§11.2). O ok do passo 7 já vale para ele: não peça ao dono outra aprovação.

1. Abra o PR: `.method/scripts/memory-pr.sh --commit "docs(memory): ..." --title "..." --body "..."`. Ele imprime o URL; o número é o fim dele. Cite esse PR ao dono como link, com o estado "aberto".
2. Faça o merge: `.method/scripts/memory-pr.sh merge <n>`. Ele confere que a branch é `docs/memory-*`, espera o check `CI` quando o PR tem um, faz o merge por rebase apagando a branch, atualiza a `main` e confere `MERGED`, e imprime `merged: <url>`. Diga ao dono esse link com o estado "já entrou, com merge". Só siga para o passo 9 quando ele sai com 0.

Se ele falha (`CI` vermelho, merge recusado ou estado diferente de `MERGED`), pare e relate ao dono: as fases não são entregues com a memória fora da `main`. Sem PR de memória, siga direto para o passo 9.

## 9. Entregue as fases

Uma fase **pode abrir agora** quando não depende de outra que ainda não entrou na `main`.

**Antes do card, compare o par.** Leia o modelo e o esforço deste chat pelo aplicativo (como no passo 1) e compare com os de cada spec, separadamente: o modelo pela família, do mais barato ao mais caro, e o esforço de `low` a `max`. Diga quais fases este chat consegue abrir (modelo e esforço iguais ou abaixo dos seus) e o par que ele precisaria ter para abrir todas. No celular e na web, nenhuma fase abre daqui.

**Com ferramenta de abrir chats** (o desktop), ofereça num card de escolha as duas formas de abrir (§2 item 3), com o custo de cada uma no texto das opções:

- **O planejamento abre**: o dono não digita nada; quando as fases param, o aplicativo acorda este chat, e isso custa um turno com o contexto inteiro do planejamento.
- **O dono abre**: o dono abre um chat por fase e cola a linha; nada acorda o planejamento.

**Sem ferramenta de abrir chats** (celular, web), só existe a segunda forma, sem card.

### O planejamento abre

Abra um chat por fase que pode abrir agora, no checkout principal e sem o worktree do aplicativo (o worktree é do `open-phase.sh`), com o modelo e o esforço da spec e a mensagem `executar #<n>`.

- Fase que depende de outra ainda aberta não abre: diga `#<n> (<modelo> · <esforço>): abre depois da #<m>`.
- Fase que pede par acima do deste chat não abre, porque a ferramenta só abre com modelo e esforço iguais ou abaixo dos seus: a primeira frase da entrega é `não abri a #<n>: <motivo>`, e a linha dela vem num bloco de copiar, com o par, para o dono abrir. Para essa fase, e para a que espera por ela, não prometa card: diga `quando a #<n> fechar, diga aqui que ela entrou`, porque só o chat que o planejamento abriu o acorda.

Acordado pelas fases depois disso, siga "Acordado pelas fases".

### Acordado pelas fases

O aplicativo não deixa o planejamento abrir chat no turno em que as fases o acordam. Por isso, acordado, ele nunca abre a fase que esperava: deixa um card para o dono abrir, ou um bloco de copiar quando a fase pede par acima do deste chat. Para cada fase que esperava por outra:

1. Confira se a anterior entrou: `gh pr list --head issue-<m> --state all --json number,state`. Não está `MERGED` (a fase ainda roda, ou parou para teste no lab): responda em uma linha e não faça mais nada por ela.
2. Está `MERGED`: compare a spec que esperava com a `main` (`gh pr diff` do PR anterior e o código atual).
   - Mudaram só caminhos ou símbolos: corrija a spec (`check`, `post`, `approve`), sem pedir novo ok, e mostre ao dono só a diferença.
   - Mudou uma etapa ou uma decisão: mostre a diferença, pare e pergunte ao dono; só siga com o ok dele (`check`, `post`, `approve`).
3. Deixe um card para o dono abrir a fase com um clique (no desktop, a proposta de chat novo do `start_session`), no checkout principal, com a mensagem `executar #<n>` e o modelo e o esforço da spec. Fase que pede par acima do deste chat não ganha card, porque a proposta só aceita par igual ou abaixo do deste chat e abriria a fase com um par mais baixo: a linha dela vem num bloco de copiar, sem card, com o par, para o dono abrir.

Sem fase esperando mas com fases abertas (`.method/scripts/integrate.sh status` não diz `none`): responda em uma linha e não faça mais nada.

Sem fase aberta nem esperando (`.method/scripts/integrate.sh status` diz `none`), rode de novo o `plan-tokens.sh` como em "Depois" (ele edita o mesmo comentário, agora com os tokens do turno em que foi acordado), mostre ao dono o `.method/scripts/integrate.sh summary <n>...` das fases do grupo, traduzido, com cada PR como link e o estado, e ofereça num card de escolha arquivar os chats que este chat abriu, pelos ids (`list_sessions` com `linked: true`), nunca pela pasta. "Sim": arquive só esses.

### O dono abre

Sem a ferramenta de abrir chats, a primeira frase da entrega é `não abri a #<n>: <motivo>` para cada fase. Só a fase que pode abrir agora vem como linha de copiar, num bloco próprio, com o par, e diga quais podem abrir juntas:

```
executar #<n>  (<modelo> · <esforço>)
```

A fase que depende de outra aparece sem bloco de copiar, com o par: `#<n> (<modelo> · <esforço>): abre depois da #<m>`. Fase aberta pelo dono não acorda o planejamento e nenhum card vem: diga `quando a #<m> fechar, diga aqui que ela entrou`.

### A fase que dependia de outra

Quando o dono diz que a anterior entrou, confira que o PR dela está `MERGED` (`gh pr list --head issue-<m> --state all --json number,state`) e só então entregue a fase que esperava por ela: a linha num bloco próprio, ou o chat aberto, na forma que o dono escolheu. O PR não está `MERGED`: diga isso ao dono e não entregue.

Antes de entregar, compare os arquivos e símbolos da spec com a `main` (`gh pr diff` do PR anterior e o código atual) e corrija a spec com `check` e `post`:

- mudaram só caminhos ou símbolos: re-aprove com `approve` sem pedir novo ok, e mostre ao dono só a diferença;
- mudou uma etapa ou uma decisão: mostre a diferença e peça o ok antes do `approve`.

### Depois

Antes da última linha, poste os tokens deste planejamento (§13): leia o esforço deste chat pelo aplicativo, como no passo 1, e rode `.method/scripts/plan-tokens.sh <primeira issue> --with <as outras, separadas por vírgula> --effort <esforço>`, sem `--with` quando planejou uma issue só e sem `--effort` quando não há ferramenta que o informe. Ele posta na primeira issue o comentário de tokens do planejamento e imprime o URL; rodado de novo nesta sessão, edita o mesmo comentário. Falhou: diga em uma linha que os tokens do planejamento ficaram de fora e siga.

**Pare de trabalhar**: não acompanhe as fases, não espere por elas e não seja o canal das dúvidas delas (§2). Acordado pelas fases, faça só o que diz "Acordado pelas fases". A última linha diz uma ação só, com quem a faz: o dono abre a fase entregue, o dono escolhe no card, ou o dono diz aqui que a fase entrou. Nunca prometa um card que o aplicativo não vai trazer.
