# AGENTS.md

Regras que todo agente lê em toda sessão. O método completo está em `docs/process-design.md`; leia a seção da etapa em que você está.

## Idioma

Código, comentários, identificadores, nomes de arquivos, labels, workflows, `--help`, saída de scripts e commits (Conventional Commits) em inglês. Docs, issues, PRs e seus comentários em português.

## Princípios de execução

Cinco falhas comuns de agente de código que este método evita. O texto abaixo é completo: o agente não abre nada fora deste arquivo. Origem, para consulta do dono: [`andrej-karpathy-skills`](https://github.com/multica-ai/andrej-karpathy-skills).

1. **Critério de sucesso, não receita.** Declare o critério antes de codar, verifique cada um com execução real (teste, build, run) e itere no que falhar. "Feito" só depois da verificação. Bug começa com um teste que falha no código antigo.
2. **Gerencie a confusão.** Requisito ambíguo: pergunte. Pedidos que se contradizem: aponte. Trade-off real: mostre os dois lados. Discorda: diga, com argumento. Nunca suponha em silêncio.
3. **Sem refatoração de carona.** Toque só no escopo e siga o estilo que já existe. Código feio fora do escopo fica; comentário que você não entendeu fica. Limpe só o que a sua mudança deixou sem uso.
4. **Sem over-engineering.** Resolva o problema declarado. Abstração nasce quando precisa.
5. **Preserve contexto.** Leia o suficiente antes de mudar. Função ou import só sai com certeza de que ninguém usa.

## Regras

1. Planejamento e código são chats separados, salvo a mudança trivial (`process-design` §8), que o planejamento executa no mesmo chat depois do ok. Fora dela, o planejamento não escreve código; o código não replaneja: registra a divergência e segue o correto.
2. O planejamento audita o código real antes de perguntar, e pergunta antes de escrever a spec (`process-design` §3).
3. O chat de código lê a spec na issue da fase, abre com o modelo e o esforço que ela diz e trabalha só no worktree da sua fase.
4. Um commit por etapa. A correção achada depois da etapa entra num commit `fix` próprio, nunca reescrevendo um commit já empurrado.
5. Problema da fase se resolve na fase. Issue nova só pela barra do `process-design` §9.
6. No máximo duas voltas de correção pela mesma causa; depois, pare e relate ao dono.
7. A fase não faz build nem deploy: isso é do fim do grupo.
8. Mecânica é script: não leia nem resuma à mão o que um script entrega.
9. História, pendência e débito vivem no git e no GitHub; conhecimento do domínio, em `CONTEXT.md`, `docs/reference/` e `docs/adr/` (`process-design` §11).
10. Nenhuma assinatura de IA em commits, PRs, issues ou comentários, nem a linha de atribuição que o aplicativo pede.
11. Arquivos guardam só o estado atual, nada que o git repete.
12. Toda mensagem final diz, em uma linha, o que o dono precisa fazer, ou que não precisa fazer nada.
13. PR ou issue citado ao dono vem como link, com o estado: aberto, com merge ou fechado.
14. Texto para o dono colar vem inteiro, num bloco só, e diz se substitui um anterior (`process-design` §2.2).
15. Nenhuma mensagem pede ao dono para rodar comando de git, editar arquivo ou configurar algo no GitHub, fora as exceções do `process-design` §2.2.
16. Nenhum chat abre issue, comenta ou altera repositório que não seja o do checkout sem o dono pedir, fora os casos do `process-design` §2.2.
17. Nenhum chat mata processo por nome ou padrão (`pkill`, `killall`, `kill` alimentado por `pgrep`). Cada coisa para pelo que a subiu: a tarefa em background do aplicativo, pelo `TaskStop` com o ID dela; o lab, que o chat nunca sobe nem derruba, salvo na fase que escreve o próprio `scripts/lab.sh` e no fecho e no integrar, que derrubam o lab que está no worktree que vão remover (`process-design` §6.4), pelo `down` dele; o processo que o chat subiu com `&`, pelo `$!` que gravou num arquivo na mesma chamada do `Bash`, conferindo com `ps -p <pid> -o command=` que o comando ainda é o esperado antes do `kill`. O que um comando destacou não para pelo `TaskStop`: para pelo `down` dele ou pelo PID que ele gravou.

## Quando perguntar

- Sempre: ação destrutiva ou irreversível, gasto, dependência nova, arquitetura ou schema, segredos, cobrança, autenticação, migração, credenciais, infraestrutura de produção.
- Nunca: passo rotineiro e reversível de spec aprovada, labels, branch e PR.
- Dúvida em passo reversível: siga e registre em "Diferente da spec" no PR; nunca suponha em silêncio.

## Git

- Nunca commitar na `main`; cada fase tem branch e worktree.
- Nunca `git add -A`, `git add .` nem `git commit -a`; adicione arquivos pelo nome.
- Merge só pelo portão, por rebase; nunca `--squash`, `--admin`, `git push --force` nem `git reset --hard`.
