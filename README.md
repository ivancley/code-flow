# code-flow

Plugin do [Claude Code](https://claude.com/claude-code) para levar uma funcionalidade do pedido à implementação. As etapas que pedem decisão humana (discovery, arquitetura, planejamento) são skills conversadas dentro do Claude Code. A implementação, que é a etapa que consome tokens e não precisa de supervisão, roda num terminal por um script que chama o `claude` uma tarefa por vez e só para quando há desvio de fluxo.

Inspirado no [harny](https://github.com/lfnovo/harny) (ciclo planner → developer → validator, com o harness como único committer) e no [por-dev](https://github.com/lfnovo/por-marketplace) (discover → design → plan → implement). A entrevista é uma adaptação da skill grill-me de Matt Pocock.

## Fluxo

```text
/code-flow:init                      uma vez por projeto
        │
/code-flow:discovery <pedido>        entrevista → spec.md → sugere a branch <slug> a partir da dev
        │
/code-flow:arquitetura <slug>        só quando a spec recomenda → arquitetura.md (+ ADRs)
        │
/code-flow:planejamento <slug>       plano.json → entrega o comando de terminal
        │
bash …/scripts/implementar.sh <slug>      no terminal, sem supervisão
        para cada tarefa:
          desenvolvedor → validador → validador de tela (se tem tela) → commit
        ao final:
          validação da branch → revisão de segurança e complexidade → docs/funcionalidades/<slug>/ → apaga .claude/changes/<slug>/
```

Ao fim do discovery e da arquitetura, a skill pergunta "Sigo para a próxima etapa agora?". Aceitando, a etapa seguinte começa na mesma conversa; recusando, você a chama depois, de preferência após um `/clear`, já que cada etapa grava em arquivo tudo o que a seguinte precisa.

## Skills

| Skill | O que faz |
|---|---|
| `/code-flow:init` | Lê o projeto, cria `docs/` se não existir, garante `.claude/` e `.data/` no `.gitignore` e propõe skills de desenvolvimento para as tecnologias encontradas, entrevistando sobre o conteúdo de cada uma |
| `/code-flow:discovery` | Classifica o pedido em pequeno ou normal; entrevista em rodadas, com as ADRs carregadas (num pedido pequeno, entrevista curta e segue direto para um plano de uma tarefa); grava `.claude/changes/<slug>/spec.md`; pode registrar ADRs; sugere a branch `<slug>` a partir de `origin/dev` ou `dev` |
| `/code-flow:arquitetura` | Decisões técnicas sobre o código real; grava `arquitetura.md` e ADRs |
| `/code-flow:planejamento` | Corta em tarefas com critérios de aceite testáveis; grava `plano.json`; entrega o comando de implementação |
| `/code-flow:validar` | O validador, chamado à mão, para uma tarefa ou para a branch (`final`) |
| `/code-flow:validar-tela` | O validador de tela, chamado à mão, com o browser-harness |
| `/code-flow:bug` | Trilha curta para defeito ou ajuste pequeno: reproduz, acha a causa raiz e gera um plano de uma tarefa para o mesmo script |
| `/code-flow:replanejar` | Ajusta o plano quando a implementação para num desvio, preservando as tarefas concluídas, e devolve o comando de retomada |
| `/code-flow:aprender` | Lê os atritos das execuções em `.claude/aprendizados/` e propõe ajustes nas skills do projeto |
| `/code-flow:revisar` | O revisor de segurança e complexidade, chamado à mão, sobre o diff da branch |

## Onde ficam os arquivos

| Caminho | Rastreado | Conteúdo |
|---|---|---|
| `.claude/changes/<slug>/` | não | `spec.md`, `arquitetura.md`, `plano.json` e `execucao/` (estado, registro de cada sessão, capturas de tela). Apagada quando a funcionalidade é concluída |
| `.claude/skills/` | não | Skills de desenvolvimento do projeto, criadas pelo `init` |
| `.claude/aprendizados/` | não | Atritos de cada execução concluída, lidos pela skill `aprender` |
| `.data/` | não | Arquivos de dados |
| `docs/adr/` | sim | ADRs do sistema, lidas no discovery e na arquitetura |
| `docs/arquitetura/` | sim | Visão geral e decisões de arquitetura |
| `docs/funcionalidades/<slug>/` | sim | Resumo de cada funcionalidade implementada |

## A implementação sem supervisão

```bash
cd /caminho/do/projeto && bash /caminho/do/plugin/scripts/implementar.sh <slug>
```

A skill de planejamento entrega esse comando com os caminhos resolvidos.

Para cada tarefa do plano, o script abre uma sessão nova do Claude Code por papel:

1. **Desenvolvedor** implementa a tarefa. Não pode commitar.
2. **Validador**, somente leitura, exercita cada critério de aceite e roda as verificações do projeto.
3. **Validador de tela**, só nas tarefas com `tem_tela: true` e só depois da aprovação do validador: abre a aplicação no Chrome com o [browser-harness](https://github.com/browser-use/browser-harness) e usa a tela.
4. **Commit**, feito pelo script, da árvore exata que foi validada.

O validador de cada tarefa roda só as verificações que cobrem o que a tarefa tocou; a suíte completa fica para a validação final da branch. Num plano de uma só tarefa é o contrário: o validador roda as verificações completas e a validação final é dispensada.

Uma reprovação devolve os motivos à mesma sessão do desenvolvedor, até três tentativas por tarefa. Depois da última tarefa há a validação final da branch, a revisão e o encerramento, que escreve `docs/funcionalidades/<slug>/README.md`, atualiza o que ficou desatualizado em `docs/` e remove a pasta da change.

### Revisão de segurança e complexidade

Os validadores julgam se o código funciona. O **revisor** roda uma vez por funcionalidade, depois da validação final, somente leitura, sobre tudo o que a branch introduziu, e responde a outras duas perguntas: o código é seguro (injeção, rota sem autenticação ou autorização, segredo ou dado pessoal exposto, dependência nova) e é mais complexo do que precisava (abstração com um único uso, duplicação, código morto, configuração que ninguém pediu)?

- Achado **grave de segurança**: a execução para, como um desvio. Você corrige sem commitar; a retomada valida a correção, commita como `fix(<slug>): correções da revisão de segurança` e revisa de novo. Se for falso positivo, retome com `--sem-revisao`.
- **Demais achados**, inclusive todos os de complexidade: não interrompem. Vão para a seção "Pontos de atenção da revisão" de `docs/funcionalidades/<slug>/README.md`.

### Correções

Um plano com `"tipo": "correcao"`, gerado pela skill `bug`, roda no mesmo script com uma diferença: o encerramento não cria `docs/funcionalidades/<slug>/` — só atualiza a documentação que a correção tornou desatualizada.

### Limite de uso e teto de custo

Quando uma sessão falha por limite de uso, o script espera e tenta de novo a cada 15 minutos, por até 300 minutos (`--espera-limite`; `0` desliga). O desenvolvedor continua a mesma sessão, para não refazer o que já fez. Esgotada a espera, vira desvio. `--teto-sessao <usd>` limita o custo de cada sessão; uma sessão que estoura o teto também vira desvio.

### Aprendizados

Ao concluir, o script copia para `.claude/aprendizados/<slug>.md` os atritos da execução — motivos de reprovação, problemas apontados pelos agentes e desvios — sem sessão extra. Grava também uma linha em `.claude/aprendizados/historico.jsonl` com os números da entrega (tarefas, reprovações, desvios, custo e, por papel, sessões, custo e minutos), mostrados no resumo final. A skill `bug` anota em `escapes.md` os defeitos encontrados em funcionalidades que o fluxo já tinha entregado.

A skill `/code-flow:aprender` lê tudo isso e propõe ajustes nas skills do projeto em `.claude/skills/`, no próprio code-flow quando o atrito é do fluxo, e a retirada do que não se paga, aplicando só o que você aceitar. As decisões ficam em `decisoes.md`, para não propor de novo o que foi recusado.

### Grafo do código (opcional)

Se o [graphify](https://github.com/Graphify-Labs/graphify) está instalado e o projeto tem `graphify-out/graph.json` fora do git, as skills e as sessões do script usam o grafo para achar código e quem depende dele (`graphify query`, `explain`, `affected`), e o script o atualiza a cada tarefa, sem LLM. O `init` oferece criá-lo. Sem graphify, nada muda.

### Ao terminar

O script nunca faz merge nem push. Se existe a branch `dev`, ele imprime o comando de merge como sugestão e avisa quando a `dev` tem commits que a branch não tem.

### Garantias feitas pelo script, não pelo modelo

- O script calcula o hash da árvore de trabalho antes da validação e confere depois da validação e de novo ao preparar o commit: implementado = validado = commitado.
- Se uma sessão fizer commit, reset ou trocar de branch, a execução é interrompida.
- O encerramento só pode alterar `docs/`.
- Nada é enviado ao remoto e nenhum PR é criado.

### Desvio de fluxo

O script para com código de saída 2, toca o sino do terminal e grava `.claude/changes/<slug>/execucao/desvio.md` quando:

- o desenvolvedor reporta `bloqueado` (ambiente) ou `desvio` (o plano não bate com o código, a spec ou uma ADR);
- uma tarefa é reprovada em todas as tentativas;
- o validador de tela não consegue usar o navegador;
- a árvore de trabalho ou o histórico do git mudam fora de hora;
- uma sessão falha (por exemplo, limite de uso);
- a validação final reprova a branch;
- a revisão encontra um problema grave de segurança.

Quando o desvio é do plano (o desenvolvedor reporta que ele não bate com o código), o comando impresso abre a skill `replanejar`.

Em todo desvio o script imprime, e grava no `desvio.md`, dois comandos prontos para colar: o que resolve o problema (reabrir a sessão do desenvolvedor com `claude --resume`, desfazer um commit indevido, diagnosticar o navegador, abrir o Claude já com o relatório) e o que retoma a execução, com as mesmas opções. Na retomada as tarefas concluídas são puladas; quando há alterações não commitadas, o comando já vem com `--retomar` (valida o que está na árvore como a tarefa pendente), que você pode trocar por `--descartar` (apaga e refaz a tarefa).

### Opções

| Opção | Efeito |
|---|---|
| `--modelo <id>` | Modelo das sessões (padrão: o configurado no `claude`) |
| `--max-tentativas <n>` | Ciclos desenvolvedor/validador por tarefa (padrão: 3) |
| `--permissao <modo>` | Modo de permissão das sessões (padrão: `auto`) |
| `--com-mcp` | Mantém os servidores MCP configurados (padrão: sessões sem MCP, para não inflar o contexto) |
| `--sem-tela` | Pula a validação no navegador |
| `--sem-revisao` | Pula a revisão de segurança e complexidade |
| `--espera-limite <min>` | Tempo total de espera quando bate o limite de uso (padrão: 300; `0` desliga) |
| `--teto-sessao <usd>` | Custo máximo de cada sessão, em dólares (padrão: sem teto) |
| `--retomar` / `--descartar` | O que fazer com alterações não commitadas ao retomar |
| `--projeto <dir>` | Raiz do repositório (padrão: diretório atual) |

## Requisitos

- Claude Code, git, bash e [jq](https://jqlang.github.io/jq/).
- Para tarefas com tela: `browser-harness` no PATH e o Chrome aberto com a depuração remota permitida (`browser-harness --doctor` diagnostica).
- `.claude/` e `.data/` no `.gitignore` do projeto. O `init` cuida disso, e o script se recusa a rodar sem.

## Instalação

```bash
claude plugin marketplace add ivancley/code-flow
claude plugin install code-flow@code-flow --scope user
```

Ou a partir de uma cópia local:

```bash
claude plugin marketplace add /caminho/para/code-flow
claude plugin install code-flow@code-flow --scope user
```

Para testar sem instalar: `claude --plugin-dir /caminho/para/code-flow`.

## Avisos

- O script consome tokens da sua conta sem pedir confirmação. Cada tarefa custa ao menos duas sessões; o custo reportado pelo Claude é somado e mostrado ao final.
- As sessões rodam no modo de permissão `auto`: executam comandos no seu repositório sem perguntar, com o classificador do Claude Code barrando ações arriscadas. Com `--permissao bypassPermissions` nem isso há; use esse modo só em container ou VM descartável.
- A regra "o validador é somente leitura" é imposta bloqueando as ferramentas de edição e conferindo o hash da árvore. Um validador que altere arquivos por Bash não é impedido na hora, mas é detectado, e a execução para antes do commit.
- O validador de tela dirige o seu Chrome de verdade, com as suas sessões abertas. Ele só usa as abas que abre.

## Licença

[MIT](LICENSE). O método de entrevista é adaptado de um projeto de terceiros, também MIT; o aviso original está em [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
