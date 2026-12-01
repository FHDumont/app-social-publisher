---
name: grilling
description: Interroga o dono até não sobrar decisão aberta sobre um plano, uma decisão ou uma ideia, e grava na memória do projeto o termo e a decisão que saírem. A skill plan a usa para fechar as decisões antes da spec; o dono também a chama sozinha ("grelha isso", "me interroga", "estressa essa ideia").
---

Interrogue o dono até chegarem a um entendimento comum, e **só sobre o que ainda não está decidido**. Trate o assunto como uma árvore de decisões: cada decisão abre as que dependem dela. Pergunta repetida, pergunta já respondida na memória e pergunta cuja resposta não muda o trabalho são o custo que esta skill existe para evitar.

## Tamanho primeiro

Antes da primeira pergunta, classifique e diga ao dono qual é:

- **Correção ou ajuste**: caminho que já existe, defeito medido, nada de modelo nem tela nova. **Zero ou uma rodada.** O que a auditoria fechou vira **suposição declarada**: as suposições saem numeradas no texto, seguidas de um card só, com a opção "Aceito" (recomendada) e, porque o card pede duas, "Explica antes", que traz o porquê de cada suposição numa linha e repete o card. Para recusar uma suposição, o dono escreve no campo livre do card o número dela e o que quer no lugar; a recusa vira decisão, não rodada nova. Sem ferramenta de card, saem num bloco único que o dono aceita ou corrige numa resposta. O achado do dono não vira varredura do repositório inteiro: o que for além dele é uma linha em "Não entra" da spec, não pergunta.
- **Modelagem ou tela nova**: schema, contrato, fluxo que o dono vai ver. **Grilling completo, em rodadas.**

## Três filtros antes de cada pergunta

**Achar fato é trabalho seu, nunca do dono.**

1. **Já está decidido?** Rode `.method/scripts/search.sh <termo>`: ele procura em `CONTEXT.md`, `docs/reference/`, `docs/adr/` e `docs/repo-notes.md`, depois no git, depois nas issues e PRs. Decisão gravada vira **citação** na spec (ADR-NNN, R-NNN, o termo), não pergunta. Achado que contradiz um ADR aceito: procure outro ADR sobre a mesma coisa; conflito entre decisões é a primeira hipótese, e ADR errado se corrige com um ADR novo que o substitui, não com uma pergunta.
2. **É fato do ambiente?** Código, banco do lab, GitHub: vá olhar. Localizar ("onde está", "quantos são") vai a um subagente leve (`Explore` com `model: haiku`) que devolve só `arquivo:linha`; só a pergunta que depende do que ele achar espera por ele, o resto sai agora. Número que não fecha se resolve com o documento (o arquivo, a linha do banco, o log), não com um menu de hipóteses para o dono escolher: peça o documento.
3. **A resposta muda o trabalho?** Se não muda o que o dono vê nem o que será construído, é suposição declarada. O inverso vale: **o que o dono vê na tela** (rótulo, campo, o que um formulário pede, a ordem de um fluxo) é decisão dele e sai como pergunta com alternativas, nunca como detalhe dentro de uma recomendação. Descartar uma alternativa pede a mesma busca que a recomendação teve.

Perguntado sobre **recorte**, o dono costuma puxar para o assunto inteiro: antes de perguntar, meça o que compartilha a mesma mecânica (quantos lugares, quantas linhas) e traga o número.

## Rodadas

Pergunte de uma vez tudo o que já dá para perguntar sem chutar uma resposta que ainda não veio. Pergunta que depende de outra ainda aberta fica para a rodada seguinte. Depois espere.

O texto explica; as perguntas saem em **cards de escolha**:

- Cada pergunta da rodada é um card, com as alternativas dela. A recomendação é a primeira opção, marcada como recomendada.
- Até quatro perguntas por quadro; rodada maior usa mais de um quadro.
- O contexto, o que está em jogo e o porquê da recomendação ficam no texto antes do quadro, numerados como as perguntas (Q1, Q2...).

Sem ferramenta de card, cada pergunta sai em texto, nesta forma:

```
**Q1. <título>**: <o que está em jogo, com as alternativas numeradas>

Recomendo: <a alternativa e o porquê, em uma linha>
```

Cada rodada de respostas abre perguntas que dependiam delas. **Da terceira rodada em diante, abra a rodada dizendo qual resposta a destravou.** Se não consegue dizer, é repetição: o grilling acabou.

## Memória, na mesma passada

O que o grilling fecha e vale além desta fase vai para a memória no momento em que fecha, não no fim (`docs/process-design.md` §11.2). Escreva no checkout, sem commit; o PR de memória é da skill plan.

- **Termo negociado** (o dono corrigiu uma palavra sua, ou vocês escolheram entre dois nomes): uma linha em `CONTEXT.md`, com o descartado em "evitar". Dali em diante, use esse termo em tudo: conversa, spec e código.
- **Regra de comportamento** (o que o sistema faz, com exemplo): `R-NNN` em `docs/reference/<assunto>.md`, na forma de `.method/templates/reference.md`.
- **Decisão de arquitetura**: ADR em `docs/adr/`, na forma de `.method/templates/adr.md`, e uma linha no `docs/adr/INDEX.md`. Inclusive o "não vamos fazer", com status rejeitado, para o assunto não voltar sem fato novo.
- **ADR ou regra?** Só é ADR o que muda contrato entre partes, muda schema de forma estrutural, troca dependência ou padrão transversal, ou custa mais de uma fase para reverter. O resto é regra. Na dúvida, é regra.

A pergunta e a resposta nunca entram na memória: entra o que foi decidido.

## Fim

O grilling acaba quando não há pergunta que passe nos três filtros: toda decisão tomada ou declarada como suposição, nada suposto em silêncio. Não peça uma confirmação à parte.

- **Chamado pela skill plan:** volte para ela com as decisões; ela escreve a spec e pede o ok.
- **Chamado sozinho:** termine com as decisões em lista, uma por linha. Se gravou algo na memória, abra o PR dela com `.method/scripts/memory-pr.sh` e diga o link do PR com o estado (aberto, ou com merge depois do `merge`). Spec só nasce pela skill plan.
