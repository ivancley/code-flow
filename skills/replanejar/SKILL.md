---
name: replanejar
description: Replanejamento do code-flow — ajusta o plano de uma funcionalidade cuja implementação parou num desvio de fluxo (o plano não bate com o código, um critério é impossível, uma tarefa foi reprovada até o limite), preservando as tarefas já concluídas e commitadas, e devolve o comando de terminal que retoma a execução. Use quando o usuário pedir para corrigir o plano no meio da implementação ("replaneja", "ajusta o plano", "o plano está errado", "resolve o desvio do plano").
argument-hint: "[slug da funcionalidade]"
---

# Replanejar

A implementação sem supervisão parou porque o plano não serve mais como está. Você conversa com a pessoa, corrige o plano e devolve a execução ao script. O que já foi concluído está commitado e validado: não se mexe nisso.

Funcionalidade: `$ARGUMENTS`

## 1. Entender onde parou

1. `<slug>`: o argumento; se vazio, o nome da branch atual quando houver `.claude/changes/<branch>/`; se ainda ambíguo, liste as changes e pergunte.
2. Leia, em `.claude/changes/<slug>/`:
   - `execucao/desvio.md` — o motivo da parada e os comandos sugeridos;
   - `execucao/estado.json` — as tarefas com `status: "concluida"`;
   - `plano.json`, `spec.md` e, se existir, `arquitetura.md`;
   - o último registro da tarefa que parou (`execucao/<id>-<n>-desenvolvedor.json` e `-validador.json`): os campos `structured_output.motivo`, `motivos` e `problemas` dizem o que o agente encontrou.
3. Leia o código que a tarefa toca e confira o que o desvio afirma. O agente pode estar errado: se o plano está certo e o problema é outro (ambiente, dependência, engano do desenvolvedor), diga isso e não mexa no plano.
4. Veja o que está na árvore de trabalho: `git status --short` e `git diff HEAD`. Pode haver trabalho parcial da tarefa que parou.

Explique à pessoa, em poucas linhas, o que travou e por quê, antes de propor qualquer mudança.

## 2. Decidir o ajuste

Proponha a menor mudança que destrava a execução e peça o aceite. Decisões de produto e de arquitetura são da pessoa: quando o ajuste muda o que será entregue, pergunte em vez de escolher. Leia `${CLAUDE_PLUGIN_ROOT}/comum/entrevista.md` se precisar de mais de uma pergunta.

O que pode mudar:

- a tarefa que parou e as que ainda não rodaram: descrição, critérios, `tem_tela`, `roteiro_tela`, ordem;
- tarefas novas, inseridas entre as pendentes, e tarefas pendentes removidas ou divididas;
- os campos `verificacoes` e `app`;
- `spec.md` e `arquitetura.md`, quando a origem do desvio está neles. Corrija-os primeiro e o plano depois, para que os três continuem dizendo a mesma coisa. Decisão que contraria uma ADR vira ADR nova em `docs/adr/`, não edição silenciosa.

O que não pode mudar:

- tarefas com `status: "concluida"` em `estado.json`: mantenha o `id` e o conteúdo como estão. O script as pula pelo `id`; trocar o `id` faria a tarefa rodar de novo sobre código que já existe;
- `slug` e `branch`;
- `execucao/estado.json` e os registros das sessões: pertencem ao script.

Se uma tarefa concluída precisa ser desfeita ou corrigida, isso é trabalho novo: crie uma tarefa pendente que faça a correção, com `id` novo.

As regras de corte da skill de planejamento continuam valendo: o menor plano viável, critérios que um validador executa sozinho, intenção em vez de implementação, git não é tarefa.

## 3. Gravar

1. Regrave `.claude/changes/<slug>/plano.json` no mesmo formato. Tarefas novas recebem `id` que ainda não foi usado (`t3b`, `t7`); a ordem do arquivo é a ordem de execução.
2. Confira:
   - `jq -e '.tarefas | length > 0' .claude/changes/<slug>/plano.json`;
   - todo `id` concluído em `estado.json` continua no plano:
     `jq -n --slurpfile p .claude/changes/<slug>/plano.json --slurpfile e .claude/changes/<slug>/execucao/estado.json '[$e[0].tarefas | to_entries[] | select(.value.status == "concluida") | .key] - [$p[0].tarefas[].id]'` precisa devolver `[]`.
3. Mostre à pessoa o que mudou, em texto: tarefas alteradas, novas e removidas.

## 4. Decidir o que fazer com a árvore de trabalho

Se há alterações não commitadas, elas são o trabalho parcial da tarefa que parou. Diga o que são e recomende:

- **descartar** (`--descartar`), quando a tarefa mudou de forma que o trabalho parcial não serve, ou quando você não tem certeza de que serve. É o padrão seguro: a tarefa é refeita do zero com o plano novo;
- **aproveitar** (`--retomar`), só quando o que está na árvore já cumpre a tarefa como ficou no plano novo. O script valida a árvore como essa tarefa e commita se aprovar.

Não descarte nem commite você mesmo.

## 5. Devolver o comando

Entregue o comando de retomada, pronto para colar no terminal. Ele está em `execucao/desvio.md`, na seção "Para retomar"; ajuste só a opção `--retomar` ou `--descartar` conforme o passo 4 (sem nenhuma das duas quando a árvore está limpa).

Não execute o script: ele é para o terminal da pessoa.
