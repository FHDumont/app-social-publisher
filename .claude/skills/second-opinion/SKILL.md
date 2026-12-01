---
name: second-opinion
description: "A segunda opinião: num chat à parte, lê outro chat desta máquina e responde ao dono o que está pendente nele. Use quando o dono disser \"/second-opinion @<chat> [pergunta]\", \"segunda opinião\" ou \"revisor\", ou perguntar sobre outro chat \"o que respondo?\", \"isso está certo?\" ou \"o que faço agora?\". Só lê: não responde o card do outro chat, não comenta, não aprova nem faz merge, e não é etapa do método."
---

A segunda opinião (`CONTEXT.md`) responde ao dono sobre o que está pendente noutro chat. Ela só lê: nada no método a chama, e nada do que ela faz muda o outro chat ou o repositório dele.

## 1. Qual chat

O dono aponta o chat com `@<chat>`: o título, um pedaço dele ou o id da sessão (`local_…`). Rode `list_sessions` (com `include_archived` só se nada casar) e case a menção com o `title` e o `sessionId`, sem diferença de maiúsculas:

- casou com um chat: é esse;
- casou com mais de um: pergunte num card (no desktop, `AskUserQuestion`; sem card, em texto, e espere), com os quatro mais recentes por `lastActivityAt`, título e `cwd` em cada opção, e o campo livre para outra menção;
- não casou: diga em uma linha que nenhum chat desta máquina tem esse nome e peça a menção de novo.

Sem menção, peça a menção em uma linha e pare. O aplicativo não diz qual chat espera o dono: o `list_sessions` e o `get_session` só trazem `isRunning`, que fica true também com um `AskUserQuestion` aberto, e um chat parado pode ter terminado sem nada pendente. Por isso não há regra de reserva nem chute pelo mais recente.

Do chat escolhido, o `get_session` traz o `cwd` e o `originCwd`: o repositório dele é o `git -C <cwd> rev-parse --show-toplevel` do checkout principal, e o worktree de uma fase fica em `<repositório>/.worktrees/issue-<n>`.

### O card aberto

O `list_events` traz o texto do chat, mas de cada ferramenta só o nome: `(called mcp__ccd_turn__wrap_up)` ou `(called AskUserQuestion)`, sem a pergunta nem as opções. O texto exato do card está na transcrição local do chat:

1. A pasta é `~/.claude/projects/<originCwd com "/" e "." trocados por "-">`.
2. O arquivo é o `.jsonl` mais recente dessa pasta cuja última linha `"type":"custom-title"` tem `customTitle` igual ao título do chat. O nome do arquivo não é o id da sessão do aplicativo: ache pelo título.

   ```bash
   dir=~/.claude/projects/$(printf %s "$origin_cwd" | tr '/.' '--')
   for f in $(ls -t "$dir"/*.jsonl); do
     t=$(jq -r 'select(.type=="custom-title") | .customTitle' "$f" | tail -1)
     [ "$t" = "$title" ] && { echo "$f"; break; }
   done
   ```

3. O card é a última chamada de `AskUserQuestion` ou de `mcp__ccd_turn__wrap_up` do último turno:

   ```bash
   jq -c 'select(.type=="assistant") | .message.content[]?
     | select(.type=="tool_use" and (.name=="AskUserQuestion" or .name=="mcp__ccd_turn__wrap_up"))
     | {id, name, input}' "$f" | tail -1
   ```

   - `AskUserQuestion` está aberto quando nenhuma linha `user` tem `tool_result` com o `tool_use_id` dele. A pergunta é `questions[].question`; as opções, `questions[].options[].label`, mais "Other".
   - `wrap_up` está aberto quando nenhuma mensagem do dono veio depois dele. A pergunta é `ask`; as opções, `actions[].label` (ou o nome da `action`); sem `ask`, o chat não pediu nada e o pendente é o próximo passo que o texto final dele diz.

Sem a transcrição (chat de outra máquina, arquivo não achado, título repetido em dois arquivos com a mesma data), peça ao dono que cole o card, e os números das issues quando o chat não for desta máquina. Com o card colado e os números, a skill responde sem a conversa gravada.

Provado em 01/12/2026 contra "AI | Plan" (parado, `wrap_up` sem `ask`: o card da transcrição bateu com o que o `list_events` mostrou), contra "Execute #520" do amplug (`AskUserQuestion` aberto, com `isRunning` true e o `list_events` mostrando só `(called AskUserQuestion)`) e contra os chats em trabalho e parados do `list_sessions` daquele dia: nenhum campo do aplicativo diferencia um chat esperando o dono.

## 2. O que ler

A cada pedido, releia tudo, mesmo que este chat já tenha respondido sobre o mesmo chat: o card pode ter mudado, e a resposta anterior não vale para o card novo. Não use o histórico deste chat como fonte.

- O chat apontado: o `list_events` (o fim, e mais para trás com `before_uuid` até achar a etapa em que ele está) e o card aberto (§1).
- As issues que o chat cita, no repositório dele (`gh -R <owner/repo>`): o corpo, a spec (`.method/scripts/spec.sh show <n>`, rodado no checkout daquele repositório) e os comentários, com os pareceres do revisor de spec e do revisor do PR.
- O PR da fase, quando há: o diff (`gh pr diff`), os checks e o parecer.
- A memória daquele repositório: `CONTEXT.md`, `docs/reference/`, `docs/adr/` e `docs/repo-notes.md`, lidos por `origin/main`.

## 3. Conferir os fatos

O que o chat afirma sobre o código, confira na `main` do repositório dele, sem mexer no checkout:

```bash
git -C <repositório> fetch -q origin
git -C <repositório> show origin/main:<caminho>
git -C <repositório> grep -n "<texto>" origin/main -- <caminhos>
```

O que o chat afirma sobre um dado de produção, confira só quando o `docs/repo-notes.md` daquele repositório diz como se consulta, e só com consulta de leitura. Sem esse caminho, diga que não conferiu.

Fato que não bate vira o primeiro item da resposta, com o que o chat disse e o que a `main` mostra.

## 4. A resposta

1. **Conclusão primeiro**, em uma ou duas linhas: o que o dono responde, ou se o que o chat diz está certo.
2. **Por pergunta do card:** a opção exata, como está no card, e o porquê em uma linha. Quando a resposta certa é "Other", o texto inteiro para colar num bloco só, um bloco por destino (o card, um comentário, outro chat), dizendo se substitui um texto anterior.
3. PR e issue citados vêm como link, com o estado: aberto, com merge ou fechado.
4. O que não pôde ler ou conferir (a transcrição, um comentário, um dado de produção), em uma linha cada.
5. Última linha: "Você precisa: …", com o que o dono faz agora, ou "Você não precisa fazer nada."

Sem pergunta do dono, responda o que está pendente: o card aberto, ou o próximo passo que o chat disse quando não há card.

## 5. O que ela nunca faz

- Responder o card do outro chat, mandar mensagem a ele, aprovar spec, comentar em issue ou PR, fazer merge.
- Mudar o checkout do outro repositório: nada de `checkout`, `pull`, `switch`, `stash` nem worktree. Só `fetch` e leitura por `origin/main`; o `git status --porcelain` dele fica igual.
- Abrir issue sem o ok do dono. Com o ok, só pelo `.method/scripts/open-issue.sh` daquele repositório.
- Ler ou repetir segredo: o cadastro dos bots, `.env`, chaves.
- Ser chamada pelo método: nenhuma etapa depende dela.

## 6. Quando abrir um chat novo

A skill relê tudo a cada pedido, então o mesmo chat serve para várias perguntas sobre o mesmo trabalho. Diga ao dono para abrir um chat novo para ela quando:

- a próxima pergunta é sobre outro repositório: chat novo, para não misturar a memória de dois projetos;
- a próxima pergunta é sobre outro lote de issues: chat novo, para o contexto não carregar specs que não importam mais;
- é a conferência final de um trabalho, antes do merge ou do fecho: chat novo, para a leitura não se apoiar nas respostas anteriores.
