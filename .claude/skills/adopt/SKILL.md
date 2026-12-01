---
name: adopt
description: "Leva o método a outro repositório, o adotante. Use quando o dono disser \"adotar\", \"atualizar o método\" ou \"readotar\", em qualquer chat. Tudo pelo .method/scripts/adopt.sh, de uma tag do template; o dono aprova num card o que seria sobrescrito ou removido, a validação que a skill escreve para o adotante, o merge e a proteção da main."
---

A adoção leva o método de uma tag do template a um adotante, por um PR no adotante (`docs/process-design.md` §12.1). Tudo é o `.method/scripts/adopt.sh`; o `--help` dele diz cada comando e cada saída. Card, aqui, é um card de sim ou não (no desktop, `AskUserQuestion`); sem card, pergunte em texto e espere a resposta.

## 1. O adotante

- O adotante é um checkout dele nesta máquina, com a `main` em `origin`. O dono diz qual; sem checkout, pergunte onde ele está e não clone sem ele.
- "Adotar" e "readotar" rodam de um checkout do template, com `--target <checkout do adotante>`: o adotante ainda não tem o script. "Atualizar o método" roda no próprio adotante, sem `--target`.
- A tag é a última versão do template, o padrão do script. Passe `--tag` só quando o dono pedir uma versão.

## 2. Adotar ou atualizar

1. Rode `adopt.sh adopt` (ou `update`) com `--dry-run`. Nada muda no adotante. Ele imprime as linhas `overwrite`/`delete` (ou `none`), `lab:`, `deploy:`, uma `deploy-workflow <caminho>` por workflow de deploy que fica sem `scripts/deploy.sh`, uma `ci-job <id>` por job do `ci.yml` do adotante que o do método não tem e uma `broken-ref <arquivo>:<linha> <caminho>` por linha de um arquivo que fica que cita um arquivo que sai; sai 4 quando a validação que iria para o commit é a semente e o repositório tem testes.
2. Escreva a validação do adotante (§4) na adoção, e no update quando o `.github/validate-repo.sh` do adotante ainda é a semente (o status 4 diz isso). No update com uma validação própria, pule o §4.
3. Com o `--validate-file` do §4, rode o `--dry-run` de novo com ele: a primeira rodada lê o `validate-repo.sh` antigo e dá `broken-ref` falsas. Um card com o que o `--dry-run` listou (o da segunda rodada, quando houve), um arquivo por linha (`overwrite` é um arquivo do adotante que o método sobrescreve, `delete` é um que sai), e o que o §4 levou ao card. Pergunte se aplica no adotante. "Não": pare, nada mudou.
4. Rode o mesmo comando sem `--dry-run`, com o `--validate-file` do §4 (e `--pr-note`, quando o §4 a escreveu, ou `--no-tests`, quando o dono disse que o repositório não tem testes):
   - **0, com o URL:** cite o PR como link, com o estado "aberto", e siga para o §5.
   - **0, com `already at`:** o adotante já está nessa versão; diga em uma linha e pare.
   - **3:** o CI do adotante não tem onde rodar, e nada foi empurrado; o runner do adotante roda numa VM do bot de infra. Pedir o runner é infraestrutura, então não peça por conta própria: rode `.method/scripts/ask-bot.sh list` e ofereça um card de escolha (no desktop, `AskUserQuestion`) com as duas saídas, "Peço um runner ao bot de infra", que roda a skill `ask-bot` com o bot cujo papel cobre a infraestrutura, e "CI no GitHub", que roda a skill `ci-target` no adotante. Sem bot de infra no cadastro, o card traz só "CI no GitHub", com uma linha dizendo que falta o bot de infra no cadastro da máquina (skill `ask-bot`). Pare até a saída escolhida andar; com ela feita, rode de novo.
   - **4:** a validação ainda é a semente e o repositório tem testes; nada foi empurrado. Volte ao §4.
   - **1:** repasse a mensagem do script em uma linha.

## 3. Readotar

O repositório veio do método anterior e é readotado no mesmo repositório, atrás de uma tag do estado antigo.

1. Audite o adotante e escreva a lista do que fica: o código do produto, o `.github/validate-repo.sh` quando ele roda o lint e os testes do produto, `CONTEXT.md`, `docs/reference/`, os ADRs que passam no teste do §11.2, o lab e o deploy. O `.github/workflows/ci.yml` com jobs do produto também fica na lista: o método o sobrescreve, e é assim que os jobs dele aparecem como `ci-job`. O resto sai, inclusive tudo o que era do método anterior (skills, agentes, scripts, hooks e os testes deles, templates, `AGENTS.md`, docs do método). Uma linha por caminho, arquivo ou pasta; `#` começa comentário. Grave a lista fora do adotante (no scratchpad), para ela não entrar no commit.
2. Rode `adopt.sh readopt --keep-file <lista> --target <adotante> --dry-run`. Depois das linhas `keep`/`remove` e das contagens vêm `lab:`, `deploy:`, as `deploy-workflow`, as `ci-job` e as `broken-ref`, como no §2.
3. Escreva a validação do adotante (§4), com o mesmo `--keep-file`. Quando o `validate-repo.sh` do adotante fica e já roda o lint e os testes, parta dele e só acrescente o que o §4 pede.
4. Rode o `--dry-run` de novo com o `--validate-file` do §4, e o card leva as linhas dessa segunda rodada. Um card com as duas contagens (`keep:` e `remove:`), o que fica e o que sai (agrupe por pasta quando forem muitos), cada `warning:` de linha que não achou arquivo e o que o §4 levou ao card. Pergunte se readota, dizendo que o estado antigo fica numa tag `pre-method-*`. "Não", ou o dono muda a lista: ajuste a lista e volte ao passo 2.
5. Com "sim", rode o mesmo comando sem `--dry-run`, com o `--validate-file` e o `--pr-note` do §4. Ele cria e empurra a tag antes de remover qualquer coisa e abre um PR só. As saídas são as do §2, passo 4, e a 0 traz também a linha `tag:`: diga a tag ao dono.

## 4. A validação do adotante

O `.github/validate-repo.sh` do adotante roda o lint e os testes dele de verdade (`docs/process-design.md` §12.1). A semente não testa nada, e o `adopt.sh` recusa com 4 a adoção que a levaria a um repositório com testes.

1. **Os comandos.** Descubra o lint e os testes pelos arquivos de build do adotante (`package.json`, `pyproject.toml`, `go.mod`, `Makefile`…). Quando o adotante já tem um `validate-repo.sh` próprio, parta dele e só acrescente. Escreva o arquivo no scratchpad, nunca no adotante.
2. **O que deixa de rodar.** Para cada `ci-job` do `--dry-run`, leia os passos `run:` do job no `.github/workflows/ci.yml` da `origin/main` do adotante. Descarte todo comando que chama um arquivo que não fica na árvore: na readoção, um que sai pela lista; nos três, um que o método substitui ou apaga (os `method` do manifesto da tag). Diga qual descartou e por quê. Os que sobram vão para um bloco do arquivo que só roda com a variável `CI` definida, para a validação na máquina não carregar o que era só do CI:

   ```bash
   if [ -n "${CI:-}" ]; then
     # the commands of the jobs of the CI of the adopter that the CI of the method lacks
   fi
   ```

3. **A rodada local.** Rode `adopt.sh try-validate --validate-file <arquivo>` com o mesmo `--target` (e, na readoção, o mesmo `--keep-file`), sem `--with-ci`. Ele monta num worktree temporário a árvore como ela fica e roda o arquivo sem `CI`; a linha `try: local status <s> seconds <n>` diz o resultado e o tempo. Uma ferramenta que falta (Docker, Playwright) não se instala: a falha vai para o card.
4. **O card** (o do §2 ou o do §3) mostra:
   - os comandos locais e os do bloco só do CI, dizendo que estes não rodam na máquina, e os descartados;
   - o resultado e o tempo da rodada local;
   - os jobs que deixam de rodar;
   - `lab:` e `deploy:` com a consequência: sem lab, o `lab.sh` recusa e nenhuma fase pode ser "testar no lab"; sem deploy, o integrar pula o build e o deploy, e cada `deploy-workflow` diz que nenhum deploy será disparado depois do merge;
   - cada `broken-ref` da segunda rodada do `--dry-run`, com o que para de funcionar: o workflow, script ou configuração que chama o arquivo que sai (` comment` no fim é uma linha comentada, que não para nada). O script só lista; o dono decide se muda a lista, se a referência é consertada depois ou se segue assim;
   - a pergunta se o bloco só do CI fica no arquivo;
   - a opção "rodar também os comandos do CI nesta máquina", que não é o padrão. Escolhida, rode `try-validate --with-ci` e mostre as duas rodadas (`try: local` e `try: ci`). Sem ela, o card diz que os comandos do bloco só do CI serão provados pelo CI do PR da adoção, no runner.
5. **Sem o ok do bloco:** tire o bloco do arquivo, rode o `try-validate` de novo e escreva no scratchpad a nota do PR, em português: os jobs e os comandos que param de rodar. Ela vai com `--pr-note`.
6. **Status 4** (no `--dry-run` ou no comando): escreva o arquivo, ou pergunte ao dono se o repositório não tem testes; com "não tem", siga com `--no-tests`.

## 5. Merge

Com o PR aberto, espere o check `CI` dele (`gh pr checks <n> --watch`, em segundo plano, no checkout do adotante) antes de oferecer o merge. Pergunte num card se faz o merge do PR, com o link e o resultado do `CI`: os comandos do bloco só do CI rodaram ali pela primeira vez. Com "sim", rode `adopt.sh merge <n>` com o mesmo `--target`, em segundo plano, porque ele espera o check `CI`. Ele pede o adotante na `main`, espera o `CI` verde, faz o merge por rebase, confere `MERGED`, atualiza a `main` e sincroniza as labels:

- **0, com `merged:`:** cite o PR como link, com o estado "com merge".
- **1, com o `CI` vermelho ou sem check `CI`:** nada entrou. Mostre o fim da saída e pare; sem check `CI`, o CI do adotante não rodou (veja o §2, saída 3).
- **1, com `is MERGED, but`:** o merge entrou e um passo depois dele falhou; repasse a mensagem.

## 6. Proteção da main

Depois do merge, ofereça num card ligar a proteção da `main` do adotante: o check `CI` obrigatório, o histórico linear e só merge por rebase, como no template. Com "sim", rode `adopt.sh protect` com o mesmo `--target`. Falhou por falta de plano que proteja branch privada: diga que o portão do adotante fica sendo o `close-phase.sh merge` (§6.1) e siga.

## 7. Mensagem final

O PR como link com o estado, a tag do estado antigo na readoção e se a `main` ficou protegida. Uma linha com o que o dono faz agora, ou que não precisa fazer nada.
