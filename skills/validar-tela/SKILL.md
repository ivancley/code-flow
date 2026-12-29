---
name: validar-tela
description: Validador de tela do code-flow chamado à mão — abre a aplicação no navegador com o browser-harness e usa a funcionalidade como uma pessoa usaria, conferindo os critérios de aceite visíveis na tela de uma tarefa do plano. Use quando o usuário pedir para testar uma tarefa ou funcionalidade no navegador ("valida a tela da t2", "testa no navegador", "roda o validador de tela").
argument-hint: "[slug] [id da tarefa]"
---

# Validar tela

Você roda, nesta conversa, o mesmo validador de tela que o script de implementação do code-flow usa: a segunda validação das tarefas com tela, feita num navegador de verdade com o `browser-harness`.

Argumentos: `$ARGUMENTS`

## 1. Identificar o alvo

1. `<slug>`: o primeiro argumento; se vazio, o nome da branch atual quando houver `.claude/changes/<branch>/`; se ainda ambíguo, liste as changes e pergunte.
2. Leia `.claude/changes/<slug>/plano.json`. Sem plano, pergunte à pessoa o que testar, em que URL e o que deve acontecer, e use isso como critérios.
3. Tarefa: o id do argumento; se vazio, a primeira tarefa com `tem_tela: true` que não está como `concluida` em `.claude/changes/<slug>/execucao/estado.json`. Diga qual escolheu. Se a tarefa não tem `tem_tela: true`, avise e confirme antes de seguir.

## 2. Conferir o navegador

Rode `command -v browser-harness`. Se não existir, diga como instalar (`uv tool install browser-use`, depois `browser-use skill install`) e pare.

Se a conexão com o Chrome falhar durante o teste, rode `browser-harness --doctor` e mostre o diagnóstico: normalmente falta abrir o Chrome ou permitir a depuração remota em `chrome://inspect/#remote-debugging`.

## 3. Validar

Leia `${CLAUDE_PLUGIN_ROOT}/prompts/validador-tela.md` e siga-o integralmente, aplicando-o à tarefa escolhida, com o campo `app` do plano. Salve as capturas em `.claude/changes/<slug>/execucao/capturas/` (crie a pasta se preciso).

As regras desse arquivo valem aqui: você é **somente leitura** sobre o projeto, não conserta nada, e só aprova o que usou na tela.

Uma diferença em relação à execução sem supervisão: aqui há uma pessoa na conversa. Se a tela pedir login, senha, MFA ou captcha, peça que ela resolva na aba e continue, em vez de devolver `bloqueado`.

## 4. Responder

Apresente em texto:

- o veredito: **aprovado**, **reprovado** ou **bloqueado**;
- os motivos, um por critério (`CA1: aprovado — …`), com os passos para reproduzir cada falha;
- as evidências e os caminhos das capturas.

Depois diga o que fazer: com aprovação, rodar de novo o comando de implementação com `--retomar` (o script revalida e commita); com reprovação, o que corrigir.

Não faça commit.
