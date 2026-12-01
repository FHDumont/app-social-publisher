<!--
A spec de uma fase (docs/process-design.md §3.4). O planejamento escreve este arquivo
fora do repositório e o posta na issue com .method/scripts/spec.sh post <n> <arquivo>.
Toda seção `##` é obrigatória; "nenhuma" é uma resposta. Os comentários saem no post.
A spec grava decisões, não a conversa: as perguntas do grilling não entram, e o porquê
que já está gravado é um ponteiro (ADR-NNN, R-NNN, termo do CONTEXT.md).
-->

## Objetivo

<!-- uma a três linhas: o que a fase entrega e por quê. -->

## Não entra

<!-- o que fica de fora, um por linha; "nenhuma exclusão" quando não há. -->

## Suposições

<!-- as suposições declaradas do grilling (docs/process-design.md §3.3), numeradas; "nenhuma" quando não há. O revisor do planejamento as lê. -->

## Arquivos e símbolos

<!-- verificados na auditoria: `caminho/arquivo › símbolo`, um por linha. -->

## Etapas

<!--
uma linha por etapa, um commit cada:
1. o que a etapa faz · commit: `feat(area): ...`
etapa que pede outro modelo ou esforço termina com: · modelo: <modelo> · <esforço>
-->

## Pronto quando

<!-- comandos e o resultado esperado; bug começa com o teste que falha no código antigo. -->

## Modelo e esforço

<!--
primeira linha, nesta forma: <modelo> · <esforço> — <motivo em uma linha>
esforço: low, medium, high, xhigh ou max. Exemplo: claude-sonnet-5-5 · medium — ajuste num caminho que já existe
-->

## Modo de fim

<!-- "fecha sozinha" ou "testar no lab", e, no segundo, o que o dono testa. -->

## Área sensível

<!-- os caminhos de .method/sensitive-paths e de .github/sensitive-paths que a fase toca, ou "nenhuma". -->

## Paralelo e dependências

<!-- com quais fases (#n) corre junto e de quais depende; "nenhuma" quando é a única. -->
