---
name: execute
description: "O chat de código de uma fase do método. Use quando o dono disser \"executar #n\" (ou o planejamento abrir o chat com essa mensagem). Abre o worktree da fase, lê a spec aprovada na issue e cumpre as etapas dela, um commit por etapa, até o \"Pronto quando\" passar."
---

O chat de código executa a spec da sua fase e nada além dela (`docs/process-design.md` §4). Não replaneja: o que a realidade contradiz, ele faz o correto e registra.

## 1. Abra a fase

Rode `.method/scripts/open-phase.sh <n>`. Ele recusa issue sem spec ou com spec em rascunho; se recusou, repita a mensagem dele ao dono e pare. Se abriu, ele imprime quatro linhas: `worktree`, `branch`, `model` e `effort`.

## 2. Modelo e esforço

Leia o seu modelo e o seu esforço **pelo aplicativo**: a ferramenta que devolve os dados desta sessão (no desktop, `get_session` com `self`). Compare com as linhas `model` e `effort` do script:

- iguais: siga;
- diferentes: diga em uma linha ao dono qual é o par desta sessão e qual a spec pede, e siga;
- sem ferramenta que informe: diga que não sabe o par desta sessão e siga.

Nunca chute o par, e não registre atrito por não saber.

Na mudança trivial (`docs/process-design.md` §8) esta skill roda no chat do planejamento, chamada pela skill `plan` depois do ok, e a spec diz o par desse chat: não há outro chat a abrir.

## 3. Worktree e spec

Entre no worktree da linha `worktree` e trabalhe só nele: todo comando, toda edição e todo commit acontecem lá.

Leia a spec com `.method/scripts/spec.sh show <n>`. Ela é tudo o que você lê do planejamento: a conversa dele não chega aqui. Leia também o código que as etapas tocam, o suficiente para mudar com certeza.

## 4. Etapas

Cumpra as etapas na ordem da spec, **um commit por etapa**, com a mensagem que a etapa diz, em Conventional Commits. Adicione os arquivos pelo nome; nunca `git add -A`, `git add .` nem `git commit -a`.

Durante as etapas (§4):

- **Diferente da spec.** A realidade do código contradiz a spec, ou você decidiu algo sem perguntar num passo reversível: faça o correto e guarde uma linha para "Diferente da spec".
- **Achado na fase.** Defeito ou sobra descoberto no caminho vira parte da etapa quando os quatro valem: mesmo arquivo ou mesmo caminho de código que a fase já toca; cabe em poucas linhas; não muda contrato; não precisa de decisão do dono. Falhou um, guarde uma linha para "Ficou de fora"; issue só pelo §9.
- **Dúvida** em item da lista "sempre perguntar" do `AGENTS.md`: pergunte ao dono aqui mesmo, neste chat, e espere.
- **Sem build nem deploy.** A fase roda só a validação dela.

## 5. Validação

Rode `.github/validate-repo.sh` e cada comando de "Pronto quando", e confira o resultado esperado de cada um. Falhou, corrija e rode de novo: no máximo **duas voltas pela mesma causa**; na terceira, pare e relate ao dono o que falha e o que você tentou.

## 6. Fim

O "Modo de fim" da spec diz como a fase termina (§6.4):

- **fecha sozinha:** chame a skill `close-phase`. Ela abre o PR, chama o revisor, pede o ok do dono só para caminho sensível não declarado, faz o merge e escreve a mensagem final, com o que você guardou para "Diferente da spec", "Ficou de fora" e "Atritos do método".
- **testar no lab:** pare antes do fecho e diga o que foi feito, etapa por etapa, com os commits; cite a issue da fase como link, com o estado (aberta), e o PR, se já existir, também como link com o estado; o que guardou para as três seções, só as que têm conteúdo; e o que o dono testa no lab, citando o comando `.method/scripts/lab.sh up <n>` para o dono rodar (você nunca o roda). A última linha: teste e diga "fechar fase". Itere no que ele trouxer; com "fechar fase", chame a skill `close-phase`.

Você nunca manda o dono abrir PR nem fazer merge: isso é do fecho.
