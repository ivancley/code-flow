---
name: bug
description: Trilha curta do code-flow para defeito ou ajuste pequeno — reproduz o problema, encontra a causa raiz, grava um diagnóstico e um plano de uma tarefa em .claude/changes/<slug>/ e entrega o comando de terminal que implementa a correção sem supervisão. Use quando o usuário relatar um defeito ou pedir um ajuste pequeno em algo que já existe ("não está funcionando", "está dando erro", "corrige esse bug", "ajusta esse comportamento"). Para funcionalidade nova, use a skill discovery.
argument-hint: "[descrição do defeito ou do ajuste]"
---

# Bug

Você conduz a trilha curta do code-flow: no lugar de discovery, arquitetura e planejamento, uma única conversa que termina num plano pequeno para o mesmo script de implementação. O ganho é pular a entrevista longa; o que não se pula é entender a causa antes de corrigir.

Pedido: `$ARGUMENTS`

## 1. Entender e reproduzir

1. Se o pedido não diz o que acontece, o que era esperado e como chegar lá, pergunte só isso, de uma vez.
2. Leia o código envolvido (havendo `graphify-out/graph.json` e o `graphify` instalado, `graphify explain "<símbolo>"` e `graphify affected "<símbolo>"` mostram quem chama e quem depende), as ADRs de `docs/adr/` que tocam a área e, se existir, `docs/funcionalidades/<funcionalidade afetada>/README.md`.
3. **Reproduza.** Rode o teste, o comando ou a chamada que mostra o defeito e guarde a saída. Se não conseguir reproduzir, diga o que tentou e pergunte: não planeje a correção de um defeito que você não viu.
4. Para ajuste pequeno, sem defeito a reproduzir, confira o comportamento atual no código e descreva-o.

Você é somente leitura sobre o projeto nesta skill: não corrija nada aqui. Arquivos temporários só fora do repositório.

## 2. Causa raiz

Separe o sintoma da causa. Siga o dado ou a chamada até o ponto em que o comportamento deixa de ser o esperado, e confirme a hipótese com evidência (uma execução, um valor inspecionado), não com leitura apenas. Procure onde mais a mesma causa aparece: a correção cobre todos os lugares ou só o relatado?

Se o defeito está numa funcionalidade que o code-flow entregou (existe `docs/funcionalidades/<funcionalidade>/`), ele escapou da validação. Acrescente uma linha a `.claude/aprendizados/escapes.md` (crie se não existir): data, funcionalidade, causa raiz e por que a validação não pegou — critério que faltou no plano, caso que ninguém exercitou, teste ausente. A skill `aprender` lê esse arquivo.

Apresente à pessoa, em poucas linhas: o sintoma, a causa com `arquivo:linha`, a evidência e a correção proposta. Se houver mais de uma correção razoável, mostre as opções com a sua recomendação e deixe a pessoa escolher.

## 3. Isto cabe na trilha curta?

Cabe quando a correção é uma mudança coesa, validável de uma vez. Não cabe, e você diz isso e sugere `/code-flow:discovery`, quando:

- a correção exige decidir comportamento novo que ninguém especificou;
- ela cria ou altera entidades, contratos ou integrações;
- ela contraria uma ADR;
- ela precisaria de mais de duas tarefas.

## 4. Gravar

Escolha o `<slug>`: kebab-case, curto, começando por `corrige-` ou `ajusta-` (`corrige-total-do-carrinho`). Confirme com a pessoa.

Grave `.claude/changes/<slug>/spec.md`:

```md
# <Título>

- Slug: <slug>
- Data: <AAAA-MM-DD>
- Tipo: correção
- Tem tela: sim | não

## Sintoma

O que acontece, o que era esperado, como reproduzir (comando e saída observada).

## Causa raiz

Onde está (`arquivo:linha`), por que acontece, a evidência.

## Correção

O que muda. O que explicitamente não muda.

## Comportamentos

### C1 — <comportamento correto>

- DADO … QUANDO … ENTÃO …
```

Grave `.claude/changes/<slug>/plano.json` no formato da skill de planejamento, com o campo `"tipo": "correcao"` e, em regra, uma tarefa:

```json
{
  "funcionalidade": "<Título>",
  "slug": "<slug>",
  "tipo": "correcao",
  "branch": "<slug>",
  "resumo": "…",
  "verificacoes": ["comando de testes", "…"],
  "tarefas": [
    {
      "id": "t1",
      "titulo": "Corrigir …",
      "descricao": "A causa, onde está, a correção escolhida e os arquivos envolvidos.",
      "criterios": [
        "Existe um teste que falha sem a correção e passa com ela: <comando>",
        "<a reprodução da seção Sintoma agora dá o resultado esperado>",
        "<a suíte que já passava continua passando: comando>"
      ],
      "tem_tela": false,
      "roteiro_tela": []
    }
  ]
}
```

- O primeiro critério é sempre o teste de regressão, salvo quando o projeto não tem testes: aí o critério é a reprodução.
- Se a correção aparece numa tela, marque `tem_tela: true`, escreva o `roteiro_tela` e preencha o campo `app` (`subir`, `url`, `observacoes`), como na skill de planejamento.
- Valide: `jq -e '.tarefas | length > 0' .claude/changes/<slug>/plano.json`.

## 5. Branch

Sugira a branch local `<slug>` a partir da `dev`:

1. `git status --short` e `git branch --show-current`. Se já estiver em `<slug>`, não há o que criar.
2. Base, nesta ordem: `origin/dev` (depois de `git fetch origin dev`, se existe o remoto); senão `dev` local; senão pergunte.
3. Mostre o comando e pergunte se pode executar: `git switch -c <slug> --no-track <base>`.
4. Alterações não commitadas iriam junto: avise e pergunte o que fazer com elas.

Não faça push e não crie pull request.

## 6. Entregar o comando

Confira as pré-condições (`.claude/` e `.data/` ignoradas, `git status --short` vazio, branch atual igual à do plano, `jq` instalado; com tela, `browser-harness` e Chrome com depuração remota) e entregue o comando, com os caminhos absolutos resolvidos:

```bash
cd "<raiz>" && bash "${CLAUDE_PLUGIN_ROOT}/scripts/implementar.sh" <slug>
```

Diga, junto do comando: numa correção o script roda desenvolvedor, validador e revisor; a validação final é dispensada quando o plano tem uma só tarefa (como em qualquer plano); em vez de criar `docs/funcionalidades/<slug>/`, o encerramento atualiza a documentação que a correção tornou desatualizada; nada é enviado ao remoto.

Não execute o script: ele é para o terminal da pessoa.
