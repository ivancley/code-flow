---
name: validar
description: Validador do code-flow chamado à mão — julga, somente leitura, se as alterações não commitadas (ou a branch inteira) cumprem os critérios de aceite de uma tarefa do plano, exercitando o comportamento em vez de só ler o código. Use quando o usuário pedir para validar uma tarefa ou a funcionalidade ("valida a tarefa t2", "roda o validador", "valida a branch"), por exemplo depois de resolver um desvio de fluxo à mão.
argument-hint: "[slug] [id da tarefa | final]"
---

# Validar

Você roda, nesta conversa, o mesmo validador que o script de implementação do code-flow usa. Ele serve para conferir um trabalho feito à mão — tipicamente depois de um desvio de fluxo — antes de retomar o script.

Argumentos: `$ARGUMENTS`

## 1. Identificar o alvo

1. `<slug>`: o primeiro argumento; se vazio, o nome da branch atual quando houver `.claude/changes/<branch>/`; se ainda ambíguo, liste as changes e pergunte.
2. Leia `.claude/changes/<slug>/plano.json`. Sem plano, não há critérios para validar: diga isso e pare.
3. Tarefa:
   - se o argumento é `final`, o alvo é a branch inteira;
   - se é um id (`t2`), o alvo é essa tarefa;
   - se vazio, o alvo é a primeira tarefa que não está como `concluida` em `.claude/changes/<slug>/execucao/estado.json` (ou a primeira do plano, se o arquivo não existe). Diga qual escolheu.

## 2. Validar

- Tarefa: leia `${CLAUDE_PLUGIN_ROOT}/prompts/validador.md` e siga-o integralmente, aplicando-o à tarefa escolhida. As alterações a julgar são as não commitadas (`git status --short`, `git diff HEAD`). A extensão das verificações é `COMPLETAS` quando o plano tem uma só tarefa e `FOCADAS` nos demais.
- `final`: leia `${CLAUDE_PLUGIN_ROOT}/prompts/validador-final.md` e siga-o. O diff acumulado é `git diff <base>..HEAD`, com a base do campo `base` de `estado.json`; se o arquivo não existe, use `git merge-base HEAD dev` (ou `origin/dev`).

As regras desses arquivos valem aqui do mesmo jeito: você é **somente leitura** sobre o projeto, não conserta nada, e só aprova o que você mesmo exercitou. Rode `git status --short` antes e depois e confira que nada mudou por sua causa.

## 3. Responder

Em vez da resposta estruturada, apresente em texto:

- o veredito: **aprovado** ou **reprovado**;
- os motivos, um por critério (`CA1: aprovado — …`), mais a linha `DIFF:` e os problemas de escopo ou regressão;
- as evidências: os comandos que rodou e o que observou.

Depois diga o que fazer:

- aprovado (tarefa): rodar de novo o comando de implementação com `--retomar`, que valida a árvore atual como a tarefa pendente, commita e segue com as próximas;
- aprovado (final): rodar de novo o comando de implementação, que conclui o encerramento;
- reprovado: o que precisa ser corrigido.

Se a tarefa tem `tem_tela: true` e foi aprovada, lembre que a validação no navegador é separada: `/code-flow:validar-tela <slug> <id>`.

Não faça commit.
