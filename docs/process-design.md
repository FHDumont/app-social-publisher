# Desenho do método

Este documento é a fonte do método. `AGENTS.md` traz só o que todo agente lê em toda sessão; o resto está aqui.

Toda regra e todo arquivo deste desenho existe por um motivo escrito ao lado. Peça sem motivo não entra; a lista do que já saiu está no §14.

## 1. Para que serve

O método organiza o trabalho de agentes de código num repositório para que o dono receba resultado de qualidade, rápido, sem ser chamado à toa. Seis princípios decidem qualquer dúvida de desenho, nesta ordem:

1. **Qualidade primeiro.** Economia de token que piora o resultado não é economia.
2. **O planejamento é o cérebro.** Ele audita o código, interroga o dono e entrega a spec mastigada. O código executa; não adivinha.
3. **Mecânica é script, raciocínio é modelo.** O que é repetitivo e não exige julgamento (listar, rotular, validar, abrir PR, conferir estado) é script. O modelo não lê texto que um script resume.
4. **Proporcional ao tamanho.** Mudança pequena fecha em minutos. Cerimônia só onde há risco.
5. **Problema da fase se resolve na fase.** Issue nova é exceção, com barra de entrada.
6. **Nada entra contra problema suposto.** Uma peça só entra quando há um defeito medido que ela resolve, e sai quando o número do §13 não mostra ganho.

O estado do método está no GitHub: a spec e a aprovação dela na issue, o PR, o parecer do revisor, os tokens e as estatísticas no PR. Por isso uma fase pode começar numa máquina e terminar noutra, e o chat da outra máquina retoma pelo que o GitHub mostra. Só é local, de uma máquina: as transcrições dos chats, o corte da sessão, os worktrees, o esforço do chat (que vive no aplicativo), o cadastro dos bots (§10) e os arquivos fora do git que o `.github/lab-links` liga (§6.5). Motivo: o dono trabalha em mais de uma máquina, e nenhuma etapa pode depender do que só existe naquela onde a fase começou.

## 2. Fluxo

Dois tipos de chat, sempre separados: o de **planejamento** e os de **código**. Motivo: um chat só para tudo consome mais e carrega no contexto o que já não serve.

1. **Planejamento.** O dono abre o chat e diz o que quer, ou pede a lista das issues abertas. O chat audita, faz o grilling e escreve a spec (§3).
2. **Ok da spec.** Um ok do dono para tudo o que foi planejado junto. Motivo: a spec é o contrato; nada é codado antes de o dono ver o que será feito. O ok grava a marca de aprovação na spec (§3.4), e a fase só executa spec aprovada. O mesmo ok vale para o PR de memória, quando o grilling gravou algo (§11.2): o planejamento o abre, faz o merge dele sem pedir outra aprovação e só entrega as fases depois que ele entra na `main`.
3. **Abertura.** Cada fase roda num chat de código próprio, no seu worktree e na sua branch, em paralelo quando as fases não tocam os mesmos arquivos de código. Depois do ok e da memória na `main`, o planejamento compara o modelo (pela família, do mais barato ao mais caro) e o esforço (de `low` a `max`) de cada spec com os do próprio chat, separadamente, e diz quais fases consegue abrir e o par que precisaria ter para abrir todas. Em seguida oferece ao dono, num quadro de escolha, as duas formas de abrir:
   - **O planejamento abre.** Os chats de código aparecem na barra lateral já trabalhando, e o dono não digita nada. O quadro diz o custo: quando as fases param, o aplicativo acorda o chat que as abriu com uma nota de cada uma, num aviso só para todas, e isso custa um turno com o contexto inteiro do planejamento. Ao ser acordado, ele confere a fase que esperava por outra e a deixa num card para o dono abrir com um clique, ou, quando ela pede par acima do deste chat, num bloco de copiar com o par, sem card; sem fase aberta nem esperando, mostra o resumo do grupo. Sem fase esperando mas com fases abertas, responde em uma linha e não faz mais nada. O planejamento só abre chat com modelo e esforço iguais ou abaixo dos seus; a fase que pede mais abre a entrega com "não abri a #n: <motivo>" e sai como linha para o dono abrir, num bloco de copiar com o par.
   - **O dono abre.** O planejamento entrega uma linha por fase ("executar #n", com o modelo e o esforço da spec) e diz quais podem abrir juntas. O dono abre um chat novo para cada uma, com esse modelo e esse esforço, e cola a linha. Nada acorda o planejamento.

   Nas duas formas, só a fase que pode abrir agora é entregue. A que depende de outra aparece com o par e "abre depois da #n", e o planejamento a entrega quando o dono diz que a anterior entrou, ou quando a anterior o acorda, depois de conferir que o PR dela está `MERGED` e de corrigir a spec pela `main`. Acordado, ele não abre a fase: o aplicativo não deixa abrir chat nesse turno, então ela fica num card, com o modelo e o esforço da spec. A que pede par acima do chat de planejamento vem num bloco de copiar, com o par, sem card: a proposta de chat tem o mesmo teto e abriria a fase com um par mais baixo. No celular e na web o planejamento não consegue abrir chats: só existe a segunda forma, sem quadro, e a entrega abre com "não abri a #n: <motivo>" para cada fase. Motivo de a escolha ser do dono: a primeira poupa o trabalho dele e a segunda poupa tokens, e quanto vale cada um muda a cada planejamento. Como a spec está na issue, qualquer chat, em qualquer máquina, executa a fase. Não existe sessão sem tela (headless): toda fase é um chat que o dono vê e controla. Só o chat aberto pelo planejamento o acorda: para a fase que o dono abre, e para a que espera por uma fase que o dono abriu, o planejamento não promete card e diz "quando a #n fechar, diga aqui que ela entrou". A última linha da entrega diz uma ação só, com quem a faz. Depois disso o planejamento **para de trabalhar**: não acompanha as fases, não espera por elas e não é o canal das dúvidas delas. Motivo: a sessão que ficava gerenciando as fases consumia de um terço a dois terços dos tokens. O chat continua na barra lateral e o dono o arquiva quando quiser, sem apagar: arquivado, o grilling continua disponível para consulta. Chat parado não consome token, e reler a conversa não custa nada. Só uma mensagem nova nele custa, porque o chat relê o contexto inteiro.
4. **Execução.** Cada chat de código executa a sua fase (§4), valida (§5) e fecha (§6). O dono só entra num deles para responder uma pergunta ou para testar no lab e dizer "fechar fase" (§6.4). O chat que terminou fica parado na barra lateral; integrar (§7) arquiva os que o chat que integra abriu. Depois do fecho, o dono também pode apagar o chat de fase: os tokens e as estatísticas dela estão no PR (§13), e nada da conversa faz falta depois.
5. **Build e deploy.** A última fase a fechar avisa o dono e oferece "integrar" (§7).

Mudança trivial tem um caminho próprio, de um chat só (§8).

### 2.1 O que o dono digita

| Frase | Onde | O que acontece |
|---|---|---|
| "planejar" ou "planejar tudo" | num chat novo | lista as issues ou recebe o pedido, audita, faz o grilling, grava a spec na issue, pede o ok e oferece as duas formas de abrir os chats de código (§2, item 3) |
| "executar #n" | num chat novo, quando o dono escolheu abrir ele mesmo; a linha vem pronta do planejamento | executa a fase cuja spec está na issue #n |
| "fechar fase" | no chat de uma fase que parou para teste | valida, abre o PR, chama o revisor quando há código, pede o ok num card só para caminho sensível não declarado, faz o merge, limpa branch e worktree e diz se faltam fases; a fase com modo "fecha sozinha" faz o mesmo sem que o dono diga nada |
| "integrar" | no card "Integrar agora?" da última fase, ou em qualquer chat | recusa enquanto houver fase aberta; senão remove os worktrees que sobraram, faz o build e o deploy do que está na `main`, uma vez, e arquiva os chats que aquele chat abriu |
| "como está o método?" | em qualquer chat | mostra a tabela das medidas: uma linha por fase e por planejamento e a taxa de reprovação do revisor (§13) |
| "CI local" ou "CI no GitHub" | em qualquer chat | troca onde o CI do repositório roda (§5.2) |
| "adotar", "atualizar o método" ou "readotar" | em qualquer chat | leva o método de uma tag do template a outro repositório por um PR, com o ok do dono no que seria sobrescrito ou removido e no merge (§12.1) |
| "/second-opinion @<chat> [pergunta]", "segunda opinião" ou "revisor" | num chat à parte | lê o chat apontado, a issue, a spec e os pareceres, confere os fatos na `main` e diz o que responder ao card dele ou o que fazer agora; só lê (§3) |

Cada frase carrega uma skill, e só nessa etapa: `plan`, `execute`, `close-phase` e `integrate`. Há mais seis: `grilling`, que a `plan` usa e que o dono também chama sozinha para estressar uma ideia, `ask-bot` (§10), `method-report` (§13), `ci-target` (§5.2), `adopt` (§12.1) e `second-opinion` (§3). Motivo de serem skills: o texto de uma etapa não pesa no contexto das outras.

O que o dono digita é a frase da tabela e os números das issues, e nada mais. Quando um chat precisa de mais do que isso para acertar, o defeito é da skill, e vira issue (§9). Motivo: o que o dono teria de explicar a cada chat se perde entre um chat e outro; escrito na skill, vale para todos. "Chat novo" vale também para o mesmo chat depois de um `/clear`: o contexto recomeça do zero do mesmo jeito.

### 2.2 O que o dono recebe

Três regras do `AGENTS.md` valem para todo chat, mesmo sem skill carregada. O motivo e as exceções de cada uma estão aqui, num lugar só.

- **Texto para colar** vem inteiro, num bloco só, e diz se substitui um anterior. Motivo: colar em pedaços erra, e sem saber se substitui o dono acumula versões do mesmo texto.
- **Nenhum comando para o dono.** Nenhuma mensagem pede ao dono para rodar comando de git, editar arquivo ou configurar algo no GitHub: o chat faz, por script. Exceções: o lab, que é do dono (§6.5); o cadastro dos bots da máquina (§10), que o agente nunca lê porque guarda as chaves, então o dono preenche o papel de cada bot, iguala as cópias `DIFFERENT` da migração e põe o arquivo em modo 600 (skill `ask-bot` §3 e §4); e o que só o dono pode fazer no aplicativo, como aprovar um card. Motivo: mecânica é script (§1, princípio 3), e comando entregue ao dono é trabalho do chat que volta para ele.
- **Outros repositórios.** Nenhum chat abre issue, comenta ou altera repositório que não seja o do checkout sem o dono pedir. Exceções: a issue de um adotante para o template (§9.3) e a adoção (§12.1). Motivo: o que um chat escreve noutro repositório chega a quem não pediu e fica fora do portão deste.

## 3. Planejamento

Roda no melhor modelo que o orçamento de tokens do dono permite naquele momento; quem escolhe é o dono, ao abrir o chat. O planejamento lê o modelo e o esforço em que está pelo aplicativo e os diz ao dono; sem ferramenta que informe, diz que não sabe, e nunca chuta o par. Se o que foi pedido exige mais do que isso (modelagem, arquitetura, causa desconhecida), avisa antes de seguir. Motivo: o erro do planejamento se multiplica em todas as fases que saem dele, mas o orçamento da semana é do dono.

Fora das etapas, o dono pode pedir uma segunda opinião (`CONTEXT.md`): num chat à parte, a skill `second-opinion` lê outro chat da mesma máquina, a issue, a spec e os pareceres, confere os fatos na `main` daquele repositório e diz o que responder ao card aberto ou o que fazer agora. Ela só lê: não responde o card, não comenta, não faz merge nem muda o checkout do outro repositório, e nada no método a chama. Relê tudo a cada pedido, e pede um chat novo para outro repositório, outro lote de issues ou a conferência final de um trabalho. Motivo: em 30/11 e 01/12 o dono montou esse chat revisor à mão em três repositórios, explicando a cada vez o que ler e como responder; escrito na skill, vale para todos.

### 3.1 O que planejar

Um script lista as issues abertas, por prioridade, com título e labels. O dono escolhe, traz um pedido novo ou pede o máximo ("planejar tudo"); no último caso o planejamento escolhe, ordena pela lista e diz o que ficou de fora e por quê. Ninguém sugere agrupamento a partir de títulos: quem agrupa é a auditoria, com os arquivos reais.

### 3.2 Auditoria

Antes da primeira pergunta ao dono, o planejamento lê por inteiro as issues escolhidas e audita o **código real** que elas tocam: arquivos, tipos, migrations, dados, testes existentes. Sai daqui:

- a lista de arquivos e símbolos de cada issue, **verificada**, não estimada;
- as fases: issues que tocam o mesmo arquivo de código viram uma fase ou uma sequência; as que não se tocam correm em paralelo;
- o que já está decidido na memória do projeto (§11) e não precisa ser perguntado.

Localizar ("onde está", "quantos são") pode ir a um subagente leve, que devolve só `arquivo:linha`. Decidir, comparar desenhos e investigar causa ficam com o planejamento.

### 3.3 Grilling

O planejamento interroga o dono até não sobrar decisão aberta, e **só sobre o que ainda não está decidido**.

**Tamanho primeiro.** Antes de perguntar, classifique e diga ao dono:

- **Correção ou ajuste** (caminho que já existe, defeito medido, nada de modelo nem tela nova): zero ou uma rodada. O que a auditoria fechou vira **suposição declarada**: saem numeradas no texto, com um card só: "Aceito", e a recusa de uma suposição pelo campo livre do card, com o número dela e o que o dono quer no lugar.
- **Modelagem ou tela nova** (schema, contrato, fluxo que o dono vai ver): grilling completo, em rodadas.

**Três filtros antes de cada pergunta:**

1. Já está decidido? Procure na memória do projeto e nas issues. Decisão gravada vira citação na spec.
2. É fato do ambiente? Código, banco do lab, GitHub: vá olhar. Achar fato nunca é trabalho do dono.
3. A resposta muda o trabalho? Se não muda o que o dono vê nem o que será construído, é suposição declarada. O inverso vale: o que o dono vê na tela (rótulo, campo, fluxo) é decisão dele e sai como pergunta.

**Rodadas.** Pergunte de uma vez tudo o que já dá para perguntar sem chutar resposta que ainda não veio. O texto explica o contexto e o porquê da recomendação; cada pergunta sai num card de escolha, com as alternativas e a recomendação como primeira opção, até quatro por quadro. Sem ferramenta de card, a pergunta sai em texto, numerada, com as alternativas e a recomendação. Motivo: o dono responde com um toque, e a recomendação não se perde no meio do texto. Pergunta que depende de outra ainda aberta fica para a rodada seguinte. Da terceira rodada em diante, a rodada abre dizendo qual resposta a destravou; se não consegue dizer, o grilling acabou.

Termo negociado e decisão tomada no grilling entram na memória do projeto na mesma passada (§11.2).

### 3.4 Spec

A spec de cada fase fica **na própria issue**, num comentário marcado, postado por script. A spec nasce **rascunho** e vira **aprovada** quando o planejamento grava o ok do dono (`spec.sh approve`); postar de novo a volta para rascunho, e a fase só executa spec aprovada. O estado é a primeira linha do comentário (a marca, que os scripts leem); a segunda diz o mesmo em palavras (`**Spec da fase #<n>: rascunho**` ou `**Spec da fase #<n>: aprovada**`), para quem abre a página da issue, e o `spec.sh show` não a imprime. Motivo: a issue já é a unidade de trabalho, o chat de código e o revisor a leem de qualquer worktree, e ela fecha junto com o PR; spec em arquivo gerava um commit para entrar e outro para sair. Pedido que chegou sem issue ganha a issue aqui.

A spec grava **decisões**, não a conversa. Cada fase traz:

- objetivo e o que **não** entra;
- as suposições declaradas do grilling (§3.3), ou "nenhuma";
- arquivos e símbolos, verificados na auditoria;
- etapas de uma linha, um commit cada;
- critério de pronto que dá para executar (comando e resultado esperado);
- **modelo e esforço da fase, com o motivo em uma linha**; uma etapa que pede par diferente diz o dela;
- modo de fim: fecha sozinha, ou para antes do fecho para o dono testar no lab;
- área sensível tocada, se houver (§6.3);
- com quais fases corre em paralelo e de quais depende.

Quem escolhe o modelo e o esforço de cada fase é o planejamento, caso a caso, e o chat de código abre com esse par. Não existe tabela que traduza essa escolha.

### 3.5 Revisão da spec

Toda spec que não é mudança trivial (§8) passa por um revisor de contexto limpo depois de postada e antes do card de ok, como o código passa antes do merge (§6.2). O revisor é o agente `.claude/agents/plan-reviewer.md`, no mesmo nível de modelo do planejamento. A skill `plan` o chama com os números das issues, e mais nada. Ele lê cada issue, a spec em rascunho com as suposições, o código que ela toca na `main`, o `AGENTS.md`, este desenho e a memória do projeto (§11.2), nunca a conversa do planejamento. Procura os erros que já apareceram no método, listados no agente (spec contra código que mudou, trabalho devolvido ao dono, remoção sem lista nem ok, suposição que é decisão do dono, entre outros), e, onde dá, confere com dado real: roda o comando do "Pronto quando" que já existe, se ele não muda nenhum arquivo do git, e lê o PR ou a transcrição que a spec cita. Cada achado vem com o trecho da spec, o caso concreto e se é **fato** ou **decisão do dono**.

O **parecer da spec** sai pelo `spec.sh review <n> --verdict approved|rejected --body-file <arquivo>`: um comentário novo na issue por rodada, cuja primeira linha é a marca `<!-- method:spec-review <approved|rejected> <blob> -->`, com o `git hash-object` do texto da spec (sem a marca de estado nem a linha que a repete em palavras, então o `approve` não o muda), seguida dos achados. O `spec.sh verdict <n>` diz o último parecer e se ele é da spec atual (`current`) ou de uma versão anterior (`stale`). Só conta o parecer postado pela conta do `gh` do script.

Achado que é fato, o planejamento corrige (`check`, `post`) e mostra a diferença ao dono; achado que é decisão vira pergunta no mesmo card de ok. **No máximo duas revisões**: se a segunda ainda reprova, os achados vão ao card e o dono decide; o `approve` exige um parecer, não um parecer aprovado. Motivo: enquanto o método era construído, um chat à parte fez esse papel a pedido do dono, e quase toda rodada de planejamento teve algo a corrigir.

Com o último parecer `stale`, a spec mudou depois da última revisão, e esse texto novo nenhum revisor leu. Antes do card, a skill `plan` roda a **conferência da correção** (`CONTEXT.md`): o agente `.claude/agents/spec-checker.md`, no mesmo par do `plan-reviewer`, chamado uma vez por spec `stale` com o número da issue e mais nada. Ele lê a versão revisada pelo `spec.sh reviewed <n>` (a versão, no histórico de edições do comentário da spec no GitHub, cujo blob é o do último parecer) e a atual pelo `spec.sh show <n>`, confere só os fatos novos da diferença no código da `main` e devolve ao planejamento os fatos errados ou "nada a corrigir"; não posta nada na issue. Não é uma terceira revisão: não relê a spec inteira, roda uma vez e não reprova. Fato errado, o planejamento corrige (`check`, `post`) sem rodar a conferência de novo, e o card diz, em uma linha por correção, o que foi corrigido depois dela; se o `reviewed` não acha a versão revisada, o card diz "não conferido: versão revisada não encontrada". Com o parecer `current`, nada roda a mais. O card de ok nunca pede aceite de um texto que o chat não mostrou nem embute uma decisão num "aprovo tudo". Motivo: em 30/11 e 01/12, o chat revisor à parte pegou à mão o que os revisores do método não cobriam: a correção feita depois da última revisão (na amplug#508, a spec corrigida separava um Reset por um evento "no mesmo minuto" que o código só grava 3 min depois), a premissa que ninguém mediu (amplug#516), a regra de detecção que ninguém rodou contra o histórico (amplug#514, que abriu problema pelo desplugue do dono e virou a amplug#520) e o card que pedia aceite de suposições que não estavam no chat. Os dois erros do meio entraram na lista do `plan-reviewer`.

## 4. Execução

O chat de código lê a spec na issue da sua fase e trabalha só no seu worktree.

O worktree de cada fase fica em `.worktrees/issue-<n>`, na raiz do repositório e fora do git. O `open-phase.sh` o cria quando a fase abre, nas duas formas de abertura (§2), na branch `issue-<n>`: recusa spec em rascunho, reaproveita o worktree ou a branch que já existem, segue `origin/issue-<n>` quando a fase começou em outra máquina e, senão, parte de `origin/main`. O fecho da fase o remove. Motivo: o dono vê a pasta e sabe pelo nome qual fase está nela, e o lab (§6.5) acha a fase sem adivinhar; a pasta que o aplicativo cria sozinho fica escondida em `.claude/worktrees/`, com nome aleatório.

- **Um commit por etapa**, Conventional Commits, e a correção achada depois da etapa num commit `fix` próprio, nunca reescrevendo um commit já empurrado. Motivo: a revisão lê etapa por etapa, e o merge por rebase preserva isso na `main`; reescrever o commit empurrado pediria `push --force`, que o portão proíbe (§6.1).
- **Diferente da spec.** Se a realidade do código contradiz a spec, ou se o chat decidiu algo sem perguntar num passo reversível, ele faz o correto e registra na seção "Diferente da spec" do PR. Essa seção é a medida da qualidade do planejamento (§13).
- **Achado na fase.** Defeito ou sobra descoberto no caminho é etapa da própria fase quando os quatro valem: mesmo arquivo ou mesmo caminho de código que a fase já toca; cabe em poucas linhas; não muda contrato; não precisa de decisão do dono. Falhou um, vai para a seção "Ficou de fora" do PR; issue só pelo §9.
- **Dúvida** em item da lista "sempre perguntar" do `AGENTS.md`: o próprio chat de código pergunta ao dono.
- **Sem build nem deploy.** A fase roda só a validação dela (§5). Motivo: build e deploy por fase repetem o mesmo trabalho; acontecem uma vez (§7).

O PR tem no máximo três seções além do resumo, e seção vazia não aparece: "Diferente da spec", "Ficou de fora" e "Atritos do método".

## 5. Validação e CI

### 5.1 Na máquina

A fase roda o `.github/validate-repo.sh`, onde cada repositório põe o próprio lint e os próprios testes. O método não acrescenta nada a isso num adotante. No template, o `validate-repo.sh` roda todos os testes do método, em paralelo (`VALIDATE_JOBS` limita quantos de uma vez).

Os testes do método **não são copiados para os adotantes**. Motivo: numa fase de produto, o código do produto validava em 17 a 21 segundos e a suíte do método, que o diff não tocava, levava de 20 a 40 minutos.

### 5.2 CI

Caixas pequenas, em paralelo, com um único check de portão no fim.

```
Changes ─┬─ Policy ─────────────────────────┐
         └─ caixas do estágio 1 ─ estágio 2 ┴─ CI (portão)
```

- **Changes** vê o que o PR mudou e decide quais caixas rodam. PR só de docs roda Changes, Policy e CI.
- **Configuração sem teste** vai no `.github/ci-no-tests`, uma semente: cada linha é um caminho, uma pasta terminada em `/` ou um glob, com o casamento dos caminhos sensíveis (§6.3), e `#` comenta. Cabe nele só configuração que nenhum teste lê (`.gitleaks.toml`, `.github/lab-links`). PR cujo diff só tem `docs/`, `.md` na raiz e caminhos da lista pula as caixas de teste, mas pede o parecer do revisor (§6.2) e passa pela Policy, como qualquer PR com código: o `ci-changes.sh` imprime `tests=` e `review=`, e só docs dá `review=false`. A lista é lida do commit do PR e não pode listar a si mesma, então o PR que a muda roda todas as caixas. O `ci-changes.sh` recusa, com o número da linha, a entrada que alcança `.github/workflows/`, `.method/`, `.claude/`, o próprio `.github/ci-no-tests` ou uma linha dos dois `sensitive-paths` (lida como caminho ou como padrão, o que pega `*` e `**`), e o arquivo do diff que casa com uma entrada e com uma dessas raízes; o Changes falha e o `CI` fica vermelho. O arquivo é caminho sensível do método: afrouxar o CI pede o ok do dono no merge. Motivo: um PR que só troca a configuração do gitleaks ou do lab rodava todos os testes sem que nenhum lesse o que mudou.
- **Policy** confere o que nenhum teste confere: commits no padrão, nenhuma assinatura de IA, e se o PR toca caminho sensível (§6.3). O CI não roda na edição do corpo do PR (o gatilho `edited` não existe): a Policy lê o corpo do evento do push, então o fecho passa o corpo pelo `ci-policy.sh` antes de criar ou editar o PR. Corpo editado à mão no GitHub só é relido no próximo push.
- **Tests** roda o `validate-repo.sh`. Sem o `.github/ci-boxes`, ou com ele sem linhas, é uma caixa só, `tests`, que roda o `validate-repo.sh` sem argumento. A caixa se divide em várias só quando passar de 3 minutos (os testes já rodam em paralelo dentro dela). Motivo: uma caixa única de 8 a 11 minutos falhava no fim e repetia tudo.
- **As caixas do repositório** saem do `.github/ci-boxes`, uma semente que a atualização do método não sobrescreve. Uma linha é `<caixa> <estágio> [<variável do runner>]`: o nome (`[a-z0-9-]`), `1` ou `2`, e o nome opcional de uma variável do repositório; `#` comenta. Cada caixa é um job com check do mesmo nome que roda `.github/validate-repo.sh <caixa>`: o adotante que declara caixas faz o `validate-repo.sh` aceitar o nome de cada uma, e sem argumento ele roda tudo, que é a validação da máquina (§5.1). As caixas de um estágio rodam em paralelo e uma vermelha não cancela as outras; o estágio 2 espera o estágio 1 inteiro e é pulado quando não tem caixa. `changes`, `policy` e `ci` são nomes reservados, e caixa no estágio 2 sem nenhuma no estágio 1 é recusada, porque deixaria o `CI` verde sem teste; linha inválida faz o Changes falhar com o número da linha, e o `CI` fica vermelho. `needs` livre entre caixas não existe: as caixas de um estágio são uma `matrix`, e o GitHub Actions não liga uma perna de matrix a outra. No template, `lint 1` (o shellcheck) e `tests 2` (os testes).
- **Falhou uma caixa, refaz só ela**, por script, dentro do teto de duas voltas (§6.2): o `ci-rerun.sh` refaz as caixas que falharam e as que dependem delas, também uma caixa do `.github/ci-boxes` sozinha. Nunca um PR novo para repetir o CI.
- **Nada roda completo duas vezes:** a máquina roda o que o diff alcança; o CI é a execução completa e a que vale.
- Teste que depende de espera fixa ou da velocidade da máquina é defeito do teste e se conserta.
- **Destino**: o `runs-on` vem da variável `CI_RUNS_ON` do repositório. Sem ela, repositório privado roda no runner self-hosted e público no do GitHub. O dono troca dizendo "CI local" ou "CI no GitHub" (skill `ci-target`), e o script recusa self-hosted em repositório público. Uma caixa do `.github/ci-boxes` com variável roda no runner que a variável diz, em repositório privado; sem a variável, ou vazia, vale o destino do CI. Em repositório público, e com "CI no GitHub" (`CI_RUNS_ON=ubuntu-latest`), a variável da caixa é ignorada e vale o destino do CI, para nenhuma caixa contornar a recusa de self-hosted em público. O runner de repositório privado roda numa VM que o bot de infra cria e mantém, nunca na máquina de trabalho do dono, e o método não registra runner. Motivo: a máquina de trabalho roda os chats, e um job do CI nela disputa com eles e mistura o ambiente. O método diz só as ferramentas que a validação exige, para o bot de infra instalar na VM: `shellcheck` e `jq` no template; no adotante, o que a validação dele pedir.

No template, o workflow é o `.github/workflows/ci.yml`: Changes (`ci-changes.sh`, que decide se há teste e se há parecer, e `ci-boxes.sh`, que lê o `.github/ci-boxes` do PR e escolhe o runner de cada caixa) e Policy (`ci-policy.sh`) rodam em paralelo, e depois do Changes as caixas do estágio 1 (o job `tests`) e as do estágio 2, cada estágio uma `matrix`, com `permissions: contents: read` e só `actions/checkout`; o portão `CI` falha quando uma caixa falha ou é cancelada, e caixa pulada não falha. O `ci-rerun.sh` refaz só as caixas que falharam, até a terceira tentativa.

## 6. Fecho

O fecho termina a fase sozinho, pela skill `close-phase` e pelo `close-phase.sh`, e o dono nunca recebe comando de git. O `close-phase.sh pr` roda a validação (§5.1), recusa abrir o PR se ela falha e abre o PR com `Closes #<n>`. O fecho lê só os checks da execução mais nova do CI no commit, porque a execução que a `concurrency` do `ci.yml` cancela deixa o portão `CI` vermelho; e, com o PR já aberto, o `pr` edita o corpo só quando ele mudou, e antes do push, porque a Policy do push lê o corpo do evento. Antes de criar, editar ou empurrar, o `pr` roda o `ci-policy.sh origin/main HEAD --body-file <corpo>` e recusa, sem empurrar nem editar, quando o corpo ou um commit reprova. Com o PR aberto, o `close-phase.sh checks` espera o check `CI` (§5.2): vermelho, a fase corrige ou refaz só as caixas que falharam, no teto de duas voltas (§6.2); na fila sem nenhum runner online, a skill não pede o runner por conta própria, porque infraestrutura é de "sempre perguntar" (`AGENTS.md`): oferece um card com "peço um runner ao bot de infra" (skill `ask-bot`, com o bot cujo papel cobre a infraestrutura) e "CI no GitHub" (skill `ci-target`), e, sem bot de infra no cadastro (§10), só "CI no GitHub", com uma linha dizendo que ele falta; até a saída escolhida andar, para com o PR aberto; com o runner ocupado, espera e diz só quantos jobs estão na frente. Com o `CI` verde, o `close-phase.sh gate` diz o que o merge ainda pede, para o commit atual da branch: `review: needed|not needed` (pelo `ci-changes.sh`: só docs não pede), `verdict: approved|rejected|none` e uma linha `sensitive: <caminho>` por caminho sensível não declarado. Ele sai com 0 quando o merge segue sem card, 5 quando falta parecer aprovado e 4 quando falta o ok do dono. Com 5, a skill chama o revisor (§6.2) e roda o `gate` de novo; com 4, pergunta num card "O PR #x toca caminhos sensíveis que a spec não declara: <caminhos>. Faço o merge?", e o "não" para com o PR aberto (§6.3); com 0, faz o merge sem card, também quando o dono disse "fechar fase". O `close-phase.sh merge` recusa o merge sem o `CI` verde, com código sem parecer aprovado do commit atual e com caminho sensível não declarado sem `--owner-ok`, a marca do sim do card; depois faz o merge por rebase, confere `MERGED`, remove o worktree, atualiza a `main` do checkout principal, apaga a branch remota e a local (esta só quando todos os commits dela estão na `main`), fecha a issue se ficou aberta e posta o comentário de tokens (§13). A mensagem final diz o que foi feito, as três seções do PR que têm conteúdo, as estatísticas (PR, commits, arquivos e linhas, testes, tempo da fase e tokens por agente, modelo e esforço) e, em uma linha, o que o dono decide e se faltam fases. Motivo: o fecho é mecânico; o julgamento do código é do revisor, e o dono só decide o que a spec não lhe mostrou.

### 6.1 Portão

A `main` só recebe merge de PR, por rebase, com o check `CI` verde e, quando há código, o parecer aprovado do revisor para o commit atual. Nunca squash (apagaria as etapas), nunca merge commit (ramificaria a história), nunca `--admin`, nunca `push --force`.

Neste repositório, a `main` é protegida no GitHub: exige o check `CI` (sem exigir a branch atualizada, porque fases em paralelo entram uma depois da outra) e histórico linear, e o repositório só aceita merge por rebase. O parecer e o ok do dono o GitHub não exige: quem os exige é o `close-phase.sh merge`, que também lê o check `CI` e recusa o merge sem ele verde, o portão inteiro num adotante cujo plano não permite proteger a branch.

### 6.2 Revisão independente

PR com código passa por um revisor de contexto limpo, no mesmo nível de modelo do planejamento, que lê a issue com a spec, o diff e a saída dos testes, nunca o resumo de quem executou. PR só de docs passa só pelo CI.

O revisor é o agente `.claude/agents/reviewer.md`. A skill `close-phase` o chama com o número da issue e o do PR, e mais nada. Ele lê a spec (`spec.sh show`), o diff (`gh pr diff`), o registro `phase-validation` do worktree e o código que o diff toca, e julga cada item do "Pronto quando", os defeitos e as regras do `AGENTS.md`; gosto e estilo entram como observação, não reprovam. Reprovam o item do "Pronto quando" que não passa, o defeito e a regra quebrada que se conserta com um commit novo, a mudança além do "Não entra" incluída. A regra que só se cumpriria reescrevendo o histórico já empurrado (a divisão dos commits em etapas, a mensagem de um commit) não reprova: vai para a seção "Para o dono decidir" do parecer, e, com o parecer aprovado, a skill `close-phase` leva essa seção à mensagem final. Motivo: a fase não conserta o histórico empurrado sem reescrever a branch, e um parecer que reprova o que não tem conserto deixa a fase num beco. O **parecer** sai pelo `close-phase.sh review <n> --commit <commit> --verdict approved|rejected --body-file <arquivo>`: um comentário no PR cuja primeira linha é a marca `<!-- method:verdict <approved|rejected> <commit> -->`, com o commit atual da branch, seguida dos motivos. O `--commit` é o commit que o revisor leu no começo (`git rev-parse issue-<n>`), e o script recusa o parecer, sem postar nada, quando a branch saiu desse commit durante a revisão (ele diz os dois commits), quando o worktree da branch, de onde quer que o `review` rode, tem arquivo rastreado alterado (ele diz cada caminho) e quando a branch não tem worktree. Arquivo não rastreado não recusa: não entra no merge, que é do commit do PR. Item do "Pronto quando" que o CI verde do `headRefOid` já provou não roda de novo, e o parecer cita o run; comando que passa de 3 minutos (o limite do §5.2) só roda quando não há outra prova. O revisor faz toda experiência que escreve arquivo numa cópia fora do repositório; quando o `review` recusa, ele não restaura nada nem roda o `review` de novo, e responde `recusado` com a mensagem do script; a skill `close-phase` então para com o PR aberto e relata ao dono. O script imprime o URL e a rodada (`round: <k>`, os pareceres do PR até ali). O parecer vale só para o seu commit, e só conta o postado pela conta do `gh` do script: commit novo na branch pede nova revisão, e um comentário de outra pessoa com a marca não aprova nada.

Motivo e ressalva: quem escreveu não enxerga o próprio erro. Mas o revisor anterior, em modelo menor, aprovou 282 de 292 revisões enquanto o resultado saía com defeito. A revisão fica com modelo forte e **em prova**: se a taxa de reprovação e os defeitos pós-merge (§13) não mostrarem que ela pega problema real, ela sai.

**No máximo duas voltas.** Reprovou, o chat corrige e pede nova revisão. Reprovou de novo, o chat para e relata ao dono, com os dois pareceres e as duas saídas: pedir outra correção, ou fazer o merge pelo GitHub, por cima do parecer, e dizer "fechar fase". A segunda é o **aceite do dono** (`CONTEXT.md`): a skill `close-phase` vê o PR da branch já `MERGED` e pula a abertura, o CI e o portão, porque o `close-phase.sh pr` só procura PR aberto e abriria outro; o `close-phase.sh merge` não faz o merge de novo, termina a limpeza e as estatísticas e, quando a revisão era necessária e o último parecer do commit da branch não é aprovado (reprovado ou nenhum), posta no PR o comentário cuja primeira linha é a marca `<!-- method:owner-accepted <commit> -->`, com o URL desse parecer ou dizendo que não havia parecer. Ele posta uma vez: rodar de novo não repete o comentário, e só conta a marca postada pela conta do `gh` do script. O script não tem opção que faça o merge sem parecer aprovado: quem aceita é o dono, pelo GitHub. O mesmo teto vale para validação e CI que falham pela mesma causa. Motivo: uma fase chegou a sete rodadas de 20 a 40 minutos.

### 6.3 Área sensível

Os caminhos em `.method/sensitive-paths` (o próprio portão, do método) e em `.github/sensitive-paths` (os do adotante: segredos, pagamento, infraestrutura de produção) pedem o ok do dono no merge. O ok da spec que declarou a área vale como esse ok.

Uma linha dos arquivos é um caminho, uma pasta terminada em `/` ou um glob; `#` comenta. O `.method/sensitive-paths` é sobrescrito pela atualização do método; o `.github/sensitive-paths` é do adotante. Valem as linhas dos dois arquivos da base e as da branch, e a comparação é uma só, a de `.method/scripts/lib/sensitive.sh`, para o `ci-policy.sh` (que só lista os caminhos no resumo do CI, sem falhar) e para o `close-phase.sh`. A seção "Área sensível" da spec aprovada declara um caminho quando um texto dela entre acentos graves é o caminho, uma pasta dele terminada em `/` ou um glob que o pega e é uma linha de um dos dois arquivos; o texto fora dos acentos graves não declara nada, para que um `*` de lista não vire um glob que declara tudo. Caminho tocado e não declarado sai no `gate` como `sensitive: <caminho>`, e o merge só segue com o sim do dono no card, que a skill passa como `close-phase.sh merge <n> --owner-ok`. Motivo: a spec que o dono aprovou já mostrou a área; o que ela não mostrou é surpresa e pede o olho dele.

### 6.4 Fases que param para teste

A fase com modo "testar no lab" para antes do fecho, diz o comando do lab e espera. O dono testa, itera no próprio chat da fase e diz "fechar fase". O agente nunca sobe nem derruba o lab do dono: o ambiente é dele. A exceção é a fase que escreve o próprio `scripts/lab.sh`: ela o roda no worktree, com estado e portas próprios, e o para pelo `down` dele. A outra exceção é o fecho (`close-phase.sh merge`) e o integrar: antes de remover um worktree, derrubam pelo `lab.sh down <n>` o lab que o registro aponta para ele, porque a pasta vai sumir e, sem ela, o dono ficaria com o lab no ar e sem comando para pará-lo. Vale nos dois modos de fim. Se o `down` falha, o worktree fica e o aviso traz a saída dele e o comando `.method/scripts/lab.sh down <n>`, que o dono roda (o lab é a exceção do §2.2); o integrar remove a sobra depois. O `lab.sh` grava o registro antes de chamar o `up` do repositório, então o lab que o dono deixou em primeiro plano, interrompeu ou que subiu pela metade continua alcançável por esse `down`.

### 6.5 Lab

Cada repositório tem o seu lab, sempre com o mesmo nome e os mesmos dois verbos: `scripts/lab.sh up` e `scripts/lab.sh down`. O que ele faz por dentro é do repositório.

O método traz um único comando para o dono, `.method/scripts/lab.sh up|down [n]`, que escolhe **de onde** subir e chama o lab do repositório lá dentro:

- uma fase aberta na máquina: sobe o worktree dela;
- várias: pergunta qual, ou recebe o número da issue;
- nenhuma: sobe o checkout principal.

Antes de chamar, ele liga no worktree os arquivos fora do git que o lab precisa (o `.env`, por exemplo), listados em `.github/lab-links`, um caminho relativo à raiz por linha (`#` comenta). Um lab no ar por vez: subir outro derruba o anterior antes. Motivo: com fases paralelas, o lab de cada repositório só sabia subir o checkout principal, e dois labs disputam as mesmas portas.

O lab para pelo `scripts/lab.sh down`, nunca pelo `TaskStop` da tarefa que o subiu nem por nome: o `TaskStop` não para o que o comando destacou. O `scripts/lab.sh` do adotante para o que subiu pelo PID que guardou. O registro é gravado antes do `scripts/lab.sh up` do repositório e só o `down` o apaga: o `up` que fica em primeiro plano, é interrompido ou falha deixa o registro, e o `up` que falha sai com o status do lab do repositório. Se o registro aponta para uma pasta que sumiu, o `lab.sh` do método o limpa sozinho no `down` e no `up` e avisa que pode haver processo órfão segurando as portas: o método não mata processo por nome, então prevenir (o fecho derruba o lab antes de remover a pasta, §6.4) é o que evita o órfão.

Quando o `up` falha, quando o `down` não acha registro e quando a pasta do `down <n>` não existe mais (esse sai com 0), o `lab.sh` lista pelo `lsof` as sobras: os processos que escutam em porta TCP com o `cwd` no checkout principal ou em `.worktrees/`, fora da pasta registrada e da escolhida enquanto elas existem, com pid, porta e pasta. Só o de pasta que sumiu entra, com os pais na mesma pasta, na linha `kill <pids>` que ele imprime e nunca roda; o de pasta viva e o de `cwd` ilegível saem só como informação, e o de fora do repositório não aparece. Sem `lsof`, ele diz isso e segue. Motivo: o lab que o dono deixou em primeiro plano ou que subiu pela metade ficava sem registro e segurava as portas sem comando para pará-lo, e o dono roda a linha `kill` com o pid que o script já conferiu, nunca por nome (regra 17 do `AGENTS.md`).

A pasta `scripts/` na raiz é do repositório. Tudo o que é do método fica em `.method/scripts/`.

## 7. Build e deploy

Nenhum chat fica aberto esperando as fases, e não existe label de grupo. O `integrate.sh status` lê se ainda há **fase aberta** (`CONTEXT.md`): issue aberta com spec aprovada, PR de fase (`issue-<n>`) aberto ou worktree de fase na máquina. O worktree cujo PR está `MERGED` é sobra, não fase aberta.

- Fase que fecha com outras em aberto termina com: "fase fechada; faltam #x e #y".
- A **última** fase a fechar termina com "todas as fases acabaram", manda uma notificação ao dono e pergunta num card "Integrar agora?", de sim ou não.
- "Integrar" dito em qualquer chat roda o mesmo `integrate.sh run`, que recusa enquanto houver fase aberta e diz quais são.

Integrar remove os worktrees que sobraram naquela máquina, derrubando antes o lab que estiver em algum deles (com o `down` falhando, a sobra fica e conta como aviso), e roda o `scripts/deploy.sh` do repositório, uma vez, sobre o que está na `main`; sem ele, diz que o build e o deploy ficaram de fora. Cada adotante escreve o seu. No template, ele marca a versão com a tag `vAAAA.MM.DD` (`.2`, `.3` no mesmo dia) e cria a versão no GitHub com as notas geradas, abertas pela seção "Quebra compatibilidade" quando algum commit desde a tag anterior tem `!`.

Depois, o chat que integrou arquiva só os chats que ele abriu, pelos ids que tem; nunca os procura pela pasta, porque o chat de fase nasce no checkout principal. Os chats que ele não abriu ficam para o dono arquivar, pelo número da fase. O planejamento que abriu as fases, acordado sem fase aberta nem esperando, mostra o resumo do grupo (`integrate.sh summary`: o PR de cada fase com o estado e o que ficou de fora sem issue) e oferece num card arquivar os chats que ele abriu.

## 8. Mudança trivial

Um chat só, sem chat de código separado, quando a mudança é uma **correção ou ajuste que o grilling fecha com zero rodadas** (§3.3) e não toca caminho sensível. O planejamento grava uma spec curta, com o par do próprio chat em "Modelo e esforço" e "fecha sozinha" em "Modo de fim", pede o ok sem passar pelo revisor da spec (§3.5), aprova a spec com `spec.sh approve <n> --trivial` e chama a skill `execute` no mesmo chat: ela abre o worktree e a branch pelo `open-phase.sh`, cumpre as etapas, valida e fecha pelo mesmo portão (§6). O comentário de tokens do fecho conta a sessão inteira, planejamento incluído, sem o comentário do `plan-tokens.sh`, e diz quais issues a sessão planejou (§13). Motivo: a menor fase pelo caminho completo custava minutos e centenas de milhares de tokens antes de mudar uma linha. Em dúvida se é trivial, não é: vai pelo §2.

## 9. Issues

### 9.1 Abertura e categorização

Toda issue aberta por agente nasce por script, a partir de um template com seções obrigatórias por tipo, e recebe as labels na criação. O dono abre issue como quiser; o script do §3.1 rotula o que faltar.

| Label | Para quê |
|---|---|
| `type:*` (feature, bug, debt) | escolhe o template e as seções obrigatórias |
| `area:*` | onde no repositório; ajuda o dono a filtrar |
| `priority:*` | a ordem da lista do §3.1 |

### 9.2 Quando uma fase abre issue

Só para o que ficou em "Ficou de fora" (§4) **e** é estrutural: muda contrato, muda schema, pede decisão do dono ou não cabe numa fase. O resto se resolve na fase ou fica como linha no PR.

### 9.3 Issue de um adotante para o template

Uma fase abre issue no template quando o defeito do **método** passa em pelo menos um:

1. custou caro à fase: bloqueou, forçou refazer uma etapa ou deu resultado falso;
2. vai atingir todo adotante, independente da configuração daquele repositório;
3. não tem contorno local.

Abaixo dessa barra (texto, mensagem confusa, incômodo de uma vez só), é uma linha na seção "Atritos do método" do PR, e nada mais.

- **No máximo uma issue por fase**, aberta no fecho, com tudo o que passou na barra.
- **Sem duplicar:** o script lista as issues abertas do template; se uma já trata do assunto, o chat comenta nela em vez de abrir outra.

O script é o `.method/scripts/template-issue.sh` (`list`, `comment` e `open`), e o template é o repositório da **origem do método**: a primeira coluna de `.github/method-origin`. Sem esse arquivo, o repositório é o próprio template, e o script diz isso e não faz nada. O `open` passa pelas mesmas seções e labels do `open-issue.sh` (§9.1) e começa o corpo com `Do adotante <owner/name>, fase #<n>`, nunca com "Aberta pela fase", que o relatório do template contaria como fase dele.

## 10. Bots

Bots são agentes de fora do repositório que respondem perguntas de uma área. Qualquer repositório fala com qualquer bot.

- **Um cadastro por máquina:** `$DUMONTECH_HOME/shared/bots.env` (padrão `~/.dumontech`), com cada bot uma vez: nome, papel, URL e chave. Nenhum repositório guarda lista nem chave de bot. Motivo: a mesma chave estava copiada em até dez arquivos, e a lista por repositório barrava conversas legítimas.
- **Formato:** uma variável por campo, `BOT_<SLUG>_NAME`, `BOT_<SLUG>_ROLE`, `BOT_<SLUG>_URL` e `BOT_<SLUG>_KEY`, com o slug em maiúsculas e `_` no lugar de `-` (`bot-a` é `BOT_BOT_A_*`). O arquivo é 600, ou o script o recusa; ele é lido, nunca executado.
- **Perguntar** (`.method/scripts/ask-bot.sh`, skill `ask-bot`): `list` mostra slug, nome e papel de cada bot, nunca a URL nem a chave. `ask <bot> <issue> "<pergunta>"` comenta a pergunta na issue com o marcador `<!-- ask:<bot>:<id> -->`, a lê de volta e chama o webhook do bot direto. A URL e os headers `Authorization: Bearer` e `X-Automation-Key` vão ao curl pela stdin, nunca num argumento. A pergunta abre com um cabeçalho em negrito, ``**Pergunta <remetente> para o bot <NAME> (<slug>)** · id `<id>` ``, para que a issue se leia sem conhecer o método. O remetente é "da fase #n" na branch `issue-<n>` e "de um chat de <owner/repo>" nas outras; `--from "do planejamento"` o troca (sempre com a preposição `do`, `da` ou `de`, ou o script recusa). O corpo do webhook tem `source`, `bot`, `repo`, `issue`, `comment_url`, `ask_id`, `reply_marker` e `reply_header`: o cabeçalho da resposta pronto, `**Resposta do bot <NAME> (<slug>) para <remetente sem a preposição>** · à [pergunta <id>](<url>)`, que o bot cola como primeira linha, antes do marcador. Bot que ignora o campo continua valendo pelo marcador. São 3 tentativas de 10 s; depois, espera até 15 min pelo comentário com `<!-- bot:<slug> reply-to:<id> -->`. Vale o marcador, não o autor. Falhou a chamada: `retry <issue> <id>` chama de novo sem postar outra pergunta, e mantém o remetente do cabeçalho da pergunta postada. Acabou o tempo: `wait <issue> <id>` só retoma a espera.
- **Migração** (`.method/scripts/migrate-bots.sh`): junta as cópias antigas, `BOT_WEBHOOK_<SLUG>_URL` e `_SECRET` dos `$DUMONTECH_HOME/projetos/*/.env` e dos arquivos citados. Mostra, por bot, os arquivos onde ele aparece e se as cópias são iguais (`same` ou `DIFFERENT`), sem imprimir os valores. Com `--write`, que só roda depois de um sim do dono num card, grava o cadastro em 600, com o nome igual ao slug e o papel vazio para o dono preencher. Recusa enquanto houver `DIFFERENT` e nunca sobrescreve um bot que já está no cadastro. As cópias antigas ficam onde estão.
- O agente nunca lê a chave: só o script a usa, na hora da chamada.

## 11. Memória do projeto

Duas memórias, com donos diferentes.

### 11.1 O que aconteceu: git e GitHub

História, entregas, pendências e débito vivem no git e no GitHub. Nenhum agente mantém arquivo de registro, e nenhum arquivo é gerado para repetir o que já está lá.

| Pergunta | Onde está |
|---|---|
| o que entrou | commits e PRs |
| o que vem, e em que ordem | issues abertas, por prioridade |
| o que está devendo | issues `type:debt` |
| o que foi planejado e por quê | a spec, na issue |
| por que a fase fez diferente | "Diferente da spec", no PR |
| onde isso foi discutido | um script de busca: memória do projeto, depois git, depois GitHub |

### 11.2 O que o sistema é: escrito pelo planejamento

Conhecimento do domínio e decisões são julgamento, e quem os escreve é o planejamento, durante o grilling.

| Arquivo | O quê | Forma |
|---|---|---|
| `CONTEXT.md` | linguagem do domínio: a mesma palavra na conversa, na spec e no código | uma linha por termo, com o termo descartado em "evitar" |
| `docs/reference/<assunto>.md` | regras de comportamento `R-NNN`: o que o sistema faz hoje | no presente, com exemplo e âncora `arquivo › símbolo`; viva e editável |
| `docs/adr/` e `docs/adr/INDEX.md` | decisões de arquitetura | texto no ADR; uma linha por ADR no índice |
| `docs/repo-notes.md` | convenções de código e como este repositório roda (stack, comandos, lab, deploy) | curto; muda raramente |

- **ADR ou regra?** Só é ADR o que muda contrato entre partes, muda schema de forma estrutural, troca dependência ou padrão transversal, ou custa mais de uma fase para reverter. O resto é regra `R-NNN`. Na dúvida, é regra.
- **Como entra:** o que o planejamento escreveu aqui vai num PR só de docs, que entra antes de as fases abrirem. O ok da spec vale também para ele: o planejamento faz o merge, por rebase, e só entrega as fases com o PR `MERGED`. Motivo: fases paralelas não disputam esses arquivos. A fase só os toca quando a realidade divergiu.
- **O que o planejamento carrega:** `CONTEXT.md` e o índice de ADRs. Regras e ADRs inteiros, só pelo ID ou por busca.
- `docs/repo-notes.md` existe separado do `AGENTS.md` porque o `AGENTS.md` vem do template e é sobrescrito nas atualizações.

## 12. Hooks e configuração

**Hook só para regra que precisa valer sempre e que já foi violada.** Regra escrita aconselha; hook barra a chamada. O método tem um hook, o `git-guard.sh`, em `.method/scripts/hooks/`, registrado em `.claude/settings.json` como `PreToolUse` do `Bash`. Ele lê o comando que o agente digita, separa as partes por `;`, `&&`, `||`, `|`, `&` e linha nova, e trata o texto entre aspas e o corpo de heredoc como dado, nunca como comando. A branch alvo vem de `git -C <pasta>` ou de um `cd <pasta>` anterior na mesma linha; sem eles, da pasta da sessão. Barra, com saída 2 e a regra do `AGENTS.md` citada:

- `git commit` com a branch alvo `main`;
- `git add -A`, `--all` e `.`;
- `git commit -a`, `--all` e `-am`;
- `git push --force`, `-f` e `--force-with-lease`;
- `git reset --hard`;
- `gh pr merge` digitado: o merge é do `close-phase.sh`, do `memory-pr.sh merge` e do `adopt.sh merge`;
- assinatura de IA (`Co-Authored-By` de Claude ou Anthropic, "Generated with [Claude Code]") na mensagem de `git commit` (`-m`, `-F <arquivo>`, heredoc), no corpo de `gh pr create|edit|comment` (`--body`, `--body-file`), no `close-phase.sh pr --body-file` e no `memory-pr.sh --commit|--body`;
- `pkill`, `killall` e `kill` alimentado por `pgrep` (`kill $(pgrep …)`, `` kill `pgrep …` `` e `xargs` cujo comando é `kill`, `pkill` ou `killall`): regra 17. Caso medido: na fase #54 do `FHDumont/runners-painel` (30/11), o `TaskStop` não derrubou o lab que o chat subira, e o chat rodou `pkill -f "tsx watch"`, que só não derrubou o lab de outra fase porque o classificador do aplicativo barrou.

Comando rodado dentro de um script não passa pelo hook. Hook novo só entra com o caso medido que ele evita.

| Arquivo | O quê |
|---|---|
| `.method/labels.tsv` | labels do método (tipo e prioridade) |
| `.github/labels.tsv` | labels do adotante (as áreas) |
| `.method/sensitive-paths` | caminhos sensíveis do método (o portão) |
| `.github/sensitive-paths` | caminhos sensíveis do adotante |
| `.github/validate-repo.sh` | lint e testes do próprio repositório |
| `.claude/settings.json` | o hook `git-guard.sh` no `PreToolUse` do `Bash` |
| `.github/lab-links` | arquivos fora do git que o lab precisa no worktree (§6.5) |
| `.github/ci-boxes` | as caixas do CI do repositório, com estágio e runner (§5.2) |
| `.github/ci-no-tests` | configuração que nenhum teste lê: o PR só com ela pula as caixas de teste e pede o parecer (§5.2) |
| `.github/method-origin` | de qual versão do template o repositório veio |
| `.method/manifest` | os arquivos do método e as sementes que a adoção leva aos adotantes (§12.1) |
| `$DUMONTECH_HOME/shared/bots.env` | os bots da máquina |
| `$DUMONTECH_HOME/estado/backup/ultimo.json` | estado da última execução do backup da máquina (não é segredo) |

Configuração ou segredo fora do projeto, no host, fica sempre em `$DUMONTECH_HOME`. Não há limite de fases paralelas nem de processos: quantas fases correm juntas é decisão da spec. Arquivo de configuração novo só entra com uma linha nesta tabela.

### 12.1 Adoção e atualização

O método chega a outro repositório, o **adotante**, pelo `.method/scripts/adopt.sh` e pela skill `adopt`, sempre de uma tag do template, baixada pelo `gh`. Motivo: a versão vem de uma tag, não do estado de um checkout, e a atualização nunca apaga o que é do adotante.

- **O que vai.** O `.method/manifest` diz, pelo nome, cada arquivo do método (`method`) e cada semente (`seed`). O arquivo do método é sobrescrito a cada atualização e apagado quando sai do manifesto. A semente, com o conteúdo em `.method/templates/seed/`, é criada quando falta e nunca sobrescrita: `CLAUDE.md`, `CONTEXT.md`, `docs/repo-notes.md`, `docs/adr/INDEX.md`, `.github/validate-repo.sh` (um esqueleto que passa e não testa nada), `.github/ci-boxes` (só comentários: a caixa única `tests`), `.github/lab-links`, `.github/labels.tsv` e `.github/sensitive-paths`. O `.claude/settings.json` ganha o hook e a atribuição vazia e mantém o resto, o `.gitignore` ganha `.worktrees/` e a `.github/method-origin` recebe `<owner/name> <tag>`. O que o adotante criou nas mesmas pastas (skills, agentes, templates de issue) não é tocado, e os testes do método não vão (§5.1). Arquivo novo do método só chega com uma linha no manifesto; um teste do template falha quando ela falta. O texto do método não cita número de regra nem de ADR do template (`R-nnn`, `ADR-nnn`), porque o manifesto não leva `docs/adr/` nem `docs/reference/`: no adotante o número aponta para nada ou para outra coisa, e um teste do template falha quando uma citação dessas aparece.
- **Como entra.** `adopt` na primeira vez, `update` nas seguintes. A skill roda antes o `--dry-run`, que lista o que seria sobrescrito (só o que o adotante criou ou mudou) e o que seria apagado; com algo na lista, o dono aprova num card. O script faz um commit numa branch `method/<tag>` do adotante e abre o PR. Antes de empurrar, confere que o CI do adotante tem onde rodar: repositório público roda no GitHub; privado precisa de `CI_RUNS_ON` ou de um runner online, ou o script para e aponta o bot de infra (`ask-bot`) e "CI no GitHub" (`ci-target`). O merge é do `adopt.sh merge`, depois do ok do dono num card: espera o `CI` verde, faz o merge por rebase, confere `MERGED`, atualiza a `main` e roda o `sync-labels.sh` do adotante. Depois, a skill oferece num card a proteção da `main`, como no template (§6.1), pelo `adopt.sh protect`. O `--dry-run` lista também cada **referência quebrada** (`broken-ref <arquivo>:<linha> <caminho>`): um caminho da `origin/main` que sai (na readoção, pela lista; no update, pelo manifesto) e que um arquivo de texto que fica, fora de `docs/` e dos `.md`, cita naquela linha, entre caracteres que não são de caminho ou logo depois de `./`, com ` comment` quando a linha é comentada. Cada arquivo é lido como fica: o do método e a semente criada, da tag; a validação, do `--validate-file`; o resto, da `origin/main`. Por isso a skill roda o `--dry-run` de novo depois de escrever a validação, e o card leva as linhas dessa segunda rodada, com o que para de funcionar. Sem `scripts/deploy.sh`, cada `.github/workflows/deploy*.yml` que fica sai como `deploy-workflow`: nenhum deploy será disparado depois do merge. O script só lista e não bloqueia: o dono decide no card. Motivo: na readoção do Vaulty (vaulty#677), o `deploy-prod.yml` ficava chamando dois scripts que saíam, e nada mostrava isso antes do merge.
- **A validação do adotante.** O adotante sai da adoção com um `.github/validate-repo.sh` que roda o lint e os testes dele de verdade. A skill descobre os comandos pelos arquivos de build do adotante (ou parte da validação própria dele, só acrescentando), escreve o arquivo fora do adotante e o passa com `--validate-file`; o `--dry-run` lista `overwrite .github/validate-repo.sh` quando ele muda o do adotante. Os três comandos recusam com status 4, antes de qualquer push ou tag e também no `--dry-run`, quando a validação que iria para o commit é a semente e a árvore como ela fica tem arquivo de teste fora de `.method/`; `--no-tests` é a saída de quem realmente não tem testes. Antes do card, o `adopt.sh try-validate` roda o arquivo num worktree temporário, na árvore como ela fica depois da adoção (na readoção, sem os arquivos que saem pela lista), sem commit, push nem tag, e imprime o resultado e o tempo. Motivo: a validação roda contra o que vai existir, não contra o checkout de hoje, que ainda tem o que vai sair. Os jobs do `ci.yml` do adotante que o do método não tem deixam de rodar, porque o método sobrescreve o arquivo: o `--dry-run` os lista (`ci-job`), e os comandos deles que sobrevivem à árvore entram, com o ok do dono, num bloco do `validate-repo.sh` que só roda com a variável `CI` definida, para a validação na máquina não carregar o que era só do CI. O `try-validate` roda sem `CI`; com `--with-ci`, uma opção do card que não é o padrão, roda também o bloco na máquina. Sem ela, o bloco é provado pelo CI do PR da adoção, que a skill espera antes de oferecer o merge. Sem o ok do bloco, o PR diz o que parou de rodar (`--pr-note`). O card mostra ainda o lab e o deploy (`lab:`, `deploy:`): sem `scripts/lab.sh` executável, o `lab.sh` recusa e nenhuma fase pode ser "testar no lab"; sem `scripts/deploy.sh`, o integrar pula o build e o deploy.
- **Readoção.** O método anterior vive em `FHDumont/ai-engineering-team-template-legacy`. O repositório que veio dele é readotado no mesmo repositório, nunca num novo: o histórico do código, as issues e os PRs continuam valendo. O chat audita o repositório e escreve a lista do que fica (o código, a validação que roda o lint e os testes do produto, o `ci.yml` com os jobs do produto, que o método sobrescreve e cujos jobs o `--dry-run` lista, `CONTEXT.md`, `docs/reference/`, os ADRs que passam no teste do §11.2, o lab e o deploy). O `readopt --dry-run` mostra o que fica e o que sai, com as contagens, e as referências quebradas a um arquivo que sai pela lista, e o dono aprova num card. O script cria e empurra a tag `pre-method-vAAAA.MM.DD` no estado antigo antes de remover qualquer coisa e aplica a remoção e a adoção num commit e num PR só. O que ficou para trás se pesquisa na tag. Ordem: um repositório pequeno como piloto; o que tem deploy de produção por último.

## 13. Medição

Quase tudo já está no GitHub e é lido na hora do relatório. Só os tokens e o esforço existem apenas na máquina em que o chat rodou: os tokens nas transcrições locais, que somem depois de algumas semanas, e o esforço no aplicativo. Por isso, no fecho da fase, o `close-phase.sh merge` posta **um comentário marcado no PR** com os tokens por agente e modelo, uma linha para a sessão em que o fecho roda (o agente `fase`) e uma para cada agente dos subagentes dela, cada uma com o seu esforço. O esforço da sessão a skill `close-phase` lê pelo aplicativo e passa com `--effort` (sem ferramenta que o informe, fica "não disponível"); o do subagente vem do `meta.json` dele ou do `effort:` do frontmatter de `.claude/agents/<agente>.md`, e o subagente sem `meta.json` entra como `subagente`. O comentário diz quantas sessões contou: um `/clear`, outro chat ou outra máquina no meio da fase ficam de fora. Depois do merge, o fecho grava o **corte da sessão** (`CONTEXT.md`) em `<git common dir>/method-session-cut/<sessão>`; o fecho seguinte na mesma sessão conta os tokens só das mensagens depois do corte (da sessão e dos subagentes), o tempo a partir da primeira mensagem do dono depois dele, e o comentário diz que contou desde o fecho anterior. O intervalo entre o corte e essa mensagem não é trabalho nem espera. Quando a sessão, depois do corte, postou spec (`spec.sh post <n>` em posição de comando, nos comandos da própria sessão, sem os subagentes: o corpo de heredoc, o texto entre aspas e o `grep` que cita o comando não contam, e o post que falhou conta), o comentário diz "A sessão contada inclui o planejamento das issues #a, #b.", em ordem crescente e sem repetição; as linhas cruas não mudam. Motivo: os tokens desse planejamento entram na fase, e quem lê o comentário precisa saber disso. Motivo: uma sessão que fecha duas fases contaria a primeira duas vezes. Motivo de ser no PR: o dono trabalha em mais de uma máquina, e um arquivo local ficaria diferente em cada uma; o comentário fica junto da fase, no GitHub, sem commit. Fase feita em duas máquinas tem dois comentários, e o relatório soma.

O planejamento também é medido. Ao parar, a skill `plan` roda o `plan-tokens.sh`, que posta na primeira issue planejada um comentário marcado com a sessão (`method:plan-tokens <sessão>`), com os tokens do planejamento por agente e modelo (o agente `planejamento` é a sessão, e cada subagente tem a sua linha), o esforço de cada um e as outras issues planejadas juntas. Acordado pelas fases, ao mostrar o resumo do grupo, ele roda de novo e edita o mesmo comentário, que passa a contar também o turno acordado.

Os dois comentários terminam, por agente e modelo, com uma **linha crua** oculta, `method:tokens-raw <agente> <modelo> <esforço> <entrada> <escrita de cache> <leitura de cache> <saída>`, com os números inteiros e `n/a` no esforço que não se sabe: a tabela do comentário é para o dono ler, a linha crua é a que o relatório soma. O relatório lê também a forma antiga, de cinco campos, sem agente nem esforço: o agente é `fase` (ou `planejamento`) e o esforço vem da linha "Esforço:" do comentário. O comentário da fase leva também a linha crua do tempo, `method:time-raw <segundos de trabalho> <segundos de espera>`: a **espera pelo dono** é a soma, para cada mensagem do dono menos a primeira (que abre a fase), do tempo entre a última entrada do assistente antes dela e essa mensagem, e, para cada card, do tempo entre o pedido (`AskUserQuestion`) e a resposta, só na transcrição da sessão; o resultado de outra ferramenta não conta; o trabalho é o resto do tempo da fase. Motivo: uma fase parada à espera de uma resposta não é uma fase lenta. Fase fechada antes dessa linha mostra só o tempo total. A issue que uma fase abre leva no corpo "Aberta pela fase #<n>" (`open-issue.sh --phase`), e é por ela que o relatório conta o ruído.

| Medida | De onde | Para quê |
|---|---|---|
| tempo do primeiro commit ao merge | GitHub | velocidade |
| trabalho e espera pelo dono | linha `method:time-raw` do comentário marcado no PR | velocidade, sem a espera |
| voltas de CI (execuções do workflow `CI` da branch) e de revisão (os pareceres) | GitHub | retrabalho |
| tokens da fase, **com cache**, por agente e modelo, e o esforço de cada agente | comentário marcado no PR | custo real, com o do revisor à parte |
| tokens do planejamento, por agente e modelo, e o esforço de cada agente | comentário marcado na issue | custo real |
| linhas em "Diferente da spec" | PR | qualidade do planejamento |
| reprovações do revisor | pareceres marcados no PR | se a revisão pega problema real |
| merges com aceite do dono | comentário `method:owner-accepted` no PR | quantas vezes o dono passou por cima do revisor |
| specs que o revisor do planejamento mandou corrigir | pareceres da spec marcados na issue | se a revisão da spec pega problema real |
| issues abertas pela fase | "Aberta pela fase #<n>" no corpo da issue | ruído |

Bugs abertos contra fase já fechada também diriam se a revisão pega problema real, mas ficam de fora enquanto não houver o vínculo entre o bug e a fase.

As medidas servem a três decisões, e o relatório as mostra quando o dono pede ("como está o método?", a skill `method-report`):

- **Uma peça em prova fica ou sai** (a revisão independente, por exemplo): pela taxa de reprovação.
- **Uma mudança no método ajudou ou piorou:** a mesma tabela, antes e depois da mudança.
- **O planejamento está entregando mastigado:** pelas linhas em "Diferente da spec" por fase.

O relatório é o `report.sh`: uma tabela no terminal, com uma linha por fase (o PR `issue-<n>` com merge, com a coluna `ACCEPTED`: `yes` quando o PR tem o comentário do aceite do dono postado pela conta do `gh`, senão `-`), uma por planejamento e, no fim, a taxa de reprovação do revisor (pareceres reprovados sobre todos os pareceres), a linha `Owner accepted over the reviewer: <k> of <m> phases` (as fases com aceite do dono sobre as fases listadas) e quantas das specs revisadas o revisor do planejamento mandou corrigir (as issues com pelo menos um parecer da spec reprovado, sobre as issues com algum parecer da spec; as fechadas como "not planned" ficam de fora). Ele lê no GitHub os repositórios do dono que têm `.method/scripts/`, ou só os que o dono pede, e por isso dá o mesmo em qualquer máquina; o `--help` diz de onde vem cada coluna. Nenhum agente lê essas medidas durante o trabalho.

## 14. Fora do método, por decisão

Estas peças existiram e saíram. Só voltam com um número do §13 que as justifique.

- sessão gerenciadora aberta durante as fases;
- sessão sem tela (headless) para abrir fase fora do desktop;
- tabela de pesos que traduz o modelo e o esforço, e a conferência do par por script;
- vagas, filas, travas e limites entre sessões;
- trace de eventos e bloco de status obrigatório no fim de cada mensagem;
- `CHANGELOG.md`, `ROADMAP.md` e arquivo de estado, à mão ou gerados;
- spec em arquivo no repositório;
- labels de grupo, de tamanho e de modo de fim;
- agente de triagem que agrupa issues pelo título;
- suíte de testes do método dentro dos adotantes;
- lista de bots por repositório;
- issue automática para todo achado;
- quadro do GitHub Projects: saiu por decisão do dono; a lista de issues por prioridade é o que mostra o trabalho.
