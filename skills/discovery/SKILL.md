---
name: discovery
description: Etapa de discovery do code-flow — entrevista quem pediu até não sobrar ambiguidade (método grill-me adaptado), carregando as ADRs do sistema, e grava a spec inicial em .claude/changes/<funcionalidade>/spec.md; ao final sugere a branch local da funcionalidade a partir da dev. Use quando o usuário quiser criar ou mudar uma funcionalidade ("quero implementar", "nova funcionalidade", "preciso de uma feature", "vamos fazer o discovery") ou retomar um discovery em aberto.
argument-hint: "[descrição da funcionalidade, caminho de um arquivo de requisitos ou slug de uma change em aberto]"
---

# Discovery

Você conduz a primeira etapa do code-flow: transformar um pedido em uma spec sem ambiguidade. O foco é **o quê e por quê**, do ponto de vista de quem usa. Como construir é assunto das etapas de arquitetura e planejamento.

Pedido recebido: `$ARGUMENTS`

Se o pedido estiver vazio, pergunte o que a pessoa quer construir e espere.

## 1. Preparar

1. Identifique a fonte do pedido: texto livre, caminho de um arquivo (leia-o) ou o slug de uma change que já existe em `.claude/changes/` (retome-a: leia o `spec.md` e continue pelas questões em aberto).
2. Defina o `<slug>` da funcionalidade: kebab-case, minúsculo, sem acentos, curto, válido como nome de branch e ainda não usado em `.claude/changes/` nem em `docs/funcionalidades/`. Diga à pessoa o slug escolhido.
3. Carregue o contexto do sistema:
   - Leia todas as ADRs de `docs/adr/`. Se forem muitas, leia títulos e status de todas e o conteúdo das que tocam o assunto.
   - Leia `docs/README.md` e o que houver em `docs/arquitetura/` e `docs/funcionalidades/` que se relacione com o pedido.
   - Se não existir a pasta `docs/`, avise que o projeto ainda não passou pelo `/code-flow:init` e siga com o que o código mostrar.
4. Explore o código relacionado ao pedido com um subagente de exploração, pedindo de volta só as conclusões: o que já existe, como funciona hoje e onde fica.

5. Classifique o tamanho e diga-o em uma linha, para a pessoa poder discordar:
   - **pequeno**: cabe em uma tarefa — uma mudança coesa em poucos arquivos, dentro dos padrões que o projeto já tem, sem entidade ou contrato novo, sem integração externa e sem tocar segurança;
   - **normal**: todo o resto. Na dúvida, normal.

   Se a entrevista mostrar que o pedido é maior do que parecia, reclassifique e avise.

## 2. Entrevistar

Leia `${CLAUDE_PLUGIN_ROOT}/comum/entrevista.md` e siga o método à risca.

Num pedido **pequeno**, a entrevista é curta: pergunte só o que o código e o pedido não respondem, em uma rodada sempre que possível, e não percorra os ramos abaixo um a um. Se não houver nada a perguntar, vá direto ao resumo de confirmação.

No discovery, a árvore de decisões cobre estes ramos. Visite todos; descarte em voz alta os que não se aplicam:

- **Problema e objetivo**: que problema resolve, para quem, e como saber que deu certo.
- **Atores e permissões**: quem usa, quem não pode usar.
- **Comportamentos**: o que cada ator consegue fazer, passo a passo, incluindo o caminho feliz e os caminhos de erro.
- **Dados**: que informações entram, saem e ficam guardadas; regras de validação; o que acontece com dados existentes.
- **Telas**: a funcionalidade tem interface? Quais telas, que estados cada uma tem (vazio, carregando, erro, sucesso), que textos importam. Isso decide se haverá validação no navegador.
- **Regras de negócio e casos-limite**: limites, concorrência, duplicidade, valores extremos.
- **Integrações**: outros sistemas, serviços ou funcionalidades afetados.
- **Fora de escopo**: o que explicitamente não será feito agora.
- **Restrições**: prazo, desempenho, segurança, compatibilidade, e o que as ADRs existentes já impõem.

Não discuta tecnologia, bibliotecas ou estrutura de código, a não ser que a pessoa traga isso como restrição.

## 3. ADRs

Durante a entrevista podem aparecer decisões que valem para o sistema além desta funcionalidade (uma regra de negócio transversal, uma política de dados, uma restrição que outras funcionalidades terão de respeitar). Para cada uma, proponha registrar uma ADR e, com o aceite da pessoa, grave-a em `docs/adr/`.

Formato e numeração: siga o das ADRs existentes. Se não houver nenhuma, use `docs/adr/NNNN-titulo-em-kebab-case.md`, com numeração de quatro dígitos a partir de `0001`, neste formato:

```md
# NNNN — Título da decisão

- Status: proposta
- Data: AAAA-MM-DD
- Funcionalidade de origem: <slug>

## Contexto

O que motivou a decisão e que forças estavam em jogo.

## Decisão

O que foi decidido, em voz ativa.

## Consequências

O que fica mais fácil, o que fica mais difícil, o que passa a ser obrigatório.

## Alternativas consideradas

O que foi descartado e por quê.
```

A ADR nasce com status "proposta" e passa a "aceita" no encerramento da implementação. Uma ADR que substitui outra diz qual, e a antiga recebe o status "substituída por NNNN".

## 4. Gravar a spec

Só depois de a pessoa confirmar o entendimento, grave `.claude/changes/<slug>/spec.md`:

```md
# Spec: <Nome da funcionalidade>

- Slug: <slug>
- Data: AAAA-MM-DD
- Tem tela: sim | não
- Tamanho: pequeno | normal
- Arquitetura: recomendada | dispensável — <motivo em uma linha>

## Contexto

Por que isso está sendo feito e o que existe hoje.

## Objetivo

O resultado esperado e como saber que foi atingido.

## Atores

Quem usa e com que permissão.

## Comportamentos

### C1 — <título>

Descrição do comportamento, do ponto de vista de quem usa.

Critérios de aceite:
- DADO <situação> QUANDO <ação> ENTÃO <resultado observável>
- …

### C2 — …

## Telas

(Só quando "Tem tela: sim".) Para cada tela: onde fica, o que mostra, os estados (vazio, carregando, erro, sucesso) e as ações possíveis.

## Dados

Informações que entram, saem e persistem; validações; impacto em dados existentes.

## Regras e casos-limite

## Fora de escopo

## Decisões da entrevista

Uma linha por decisão tomada: `P<n> — <decisão>`.

## ADRs

As ADRs existentes que se aplicam e as criadas neste discovery, com link.

## Questões em aberto

Vazio quando a spec está pronta para seguir.
```

Regras da spec:

- Cada critério de aceite descreve algo observável e verificável. "Funciona bem" não é critério.
- Sem tecnologia: nada de nomes de biblioteca, tabela, endpoint ou arquivo, a menos que seja uma restrição dada pela pessoa.
- "Arquitetura: recomendada" quando a funcionalidade cria ou altera entidades e contratos, atravessa vários módulos, toca integração externa, segurança ou desempenho, ou contraria uma ADR. "Dispensável" quando cabe nos padrões que o projeto já tem.

- Num pedido pequeno, a spec é enxuta: omita as seções que ficariam vazias e a linha "Arquitetura" é sempre "dispensável".

Mostre o caminho do arquivo e peça a aprovação da spec. Ajuste o que a pessoa pedir. Num pedido pequeno, não peça essa aprovação em separado: a confirmação do entendimento já valeu, e a pessoa aprova spec e plano juntos no planejamento.

## 5. Sugerir a branch

Com a spec aprovada, sugira criar a branch local da funcionalidade, com o nome `<slug>`, a partir da `dev`:

1. Confira o estado: `git status --short` e `git branch --show-current`. Se já estiver numa branch chamada `<slug>`, não há o que criar.
2. Descubra a base, nesta ordem:
   - se existe o remoto `origin`, rode `git fetch origin dev`; se `origin/dev` existir, a base é `origin/dev`;
   - senão, se existe a branch local `dev`, a base é `dev`;
   - senão, diga que não há branch `dev` e pergunte de qual branch partir.
3. Mostre o comando e pergunte se pode executar: `git switch -c <slug> --no-track <base>`.
4. Se houver alterações não commitadas, avise antes: elas iriam junto para a branch nova. Pergunte o que fazer com elas em vez de decidir.

Não faça push e não crie pull request: o code-flow não contempla PRs.

## 6. Próximo passo

Num pedido **pequeno**, não pergunte: invoque a skill `code-flow:planejamento` com o `<slug>`, nesta mesma conversa, sem refazer a leitura e a exploração. Ela grava o plano de uma tarefa e entrega o comando de implementação.

Num pedido normal, a próxima etapa depende da linha "Arquitetura" da spec:

- recomendada: arquitetura (`/code-flow:arquitetura <slug>`)
- dispensável: planejamento (`/code-flow:planejamento <slug>`)

Diga qual é e pergunte: **"Sigo para a próxima etapa agora?"**

- Se a pessoa aceitar, invoque a skill correspondente (`code-flow:arquitetura` ou `code-flow:planejamento`) com o `<slug>` como argumento, nesta mesma conversa. Não refaça nela a leitura e a exploração que você já fez aqui.
- Se recusar, deixe o comando da próxima etapa para ela rodar depois e lembre que um `/clear` antes reduz o consumo de tokens: a spec gravada carrega tudo o que a próxima etapa precisa.
