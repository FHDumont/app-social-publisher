---
name: method-report
description: "O relatório das medidas do método. Use quando o dono perguntar \"como está o método?\", pedir as medidas, o custo ou a taxa de reprovação do revisor, em qualquer chat. Roda o report.sh, que lê no GitHub as fases e os planejamentos de todos os repositórios do dono, e mostra a tabela."
---

O relatório mostra as medidas do método (`docs/process-design.md` §13) para as três decisões de lá: uma peça em prova fica ou sai, uma mudança no método ajudou ou piorou, o planejamento está entregando mastigado. Nenhum agente lê essas medidas durante o trabalho: só esta skill, quando o dono pede.

## 1. Rode o script

Rode `.method/scripts/report.sh`, de qualquer pasta do repositório. Sem `--repo`, ele lê todos os repositórios do dono que têm `.method/scripts/`; com o dono pedindo só alguns, passe um `--repo <dono/nome>` para cada. O `report.sh --help` diz de onde vem cada coluna: não leia nem some à mão o que ele entrega.

Saiu com erro: repita ao dono, em uma linha e em português, o que ele diz, e pare.

## 2. Mostre a tabela

Mostre as duas tabelas e a taxa como o script as entrega, com os cabeçalhos traduzidos:

- **Fases**: Repositório, Fase, Tempo, Voltas de CI, Pareceres, Reprovações, Tokens, Diferente da spec, Issues abertas;
- **Planejamentos**: Repositório, Issue, Junto com, Esforço, Tokens;
- a taxa de reprovação do revisor.

Em português, com vírgula nos decimais (`2,7M`), `not available` como "não disponível" e `n/a` como "sem CI". Cada fase vem como link da issue dela (`https://github.com/<repo>/issues/<n>`); toda fase da tabela tem o PR com merge, e isso já é o estado dela. Cada issue da coluna Issues abertas vem como link, com o estado (`gh issue view <n> -R <repo> --json state`).

Depois da tabela, no máximo três linhas com o que salta aos olhos (a fase mais cara, a que teve mais voltas, a taxa de reprovação), sem recomendar mudança no método: a decisão é do dono.

## 3. Mensagem final

Uma linha: o dono não precisa fazer nada, ou o que o erro do script pede.
