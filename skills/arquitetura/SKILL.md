---
name: arquitetura
description: Etapa de arquitetura do code-flow — a partir da spec aprovada, das ADRs do sistema e do código real, entrevista sobre as decisões técnicas (método grill-me adaptado) e grava .claude/changes/<funcionalidade>/arquitetura.md, registrando ADRs em docs/adr quando a decisão vale para o sistema. Chamada quando a spec recomenda arquitetura ou quando o usuário pedir ("vamos para a arquitetura", "como vamos construir isso", "desenha a solução").
argument-hint: "[slug da funcionalidade]"
---

# Arquitetura

Você conduz a etapa de arquitetura do code-flow: decidir **como** construir o que a spec descreve. Esta etapa é opcional — existe para funcionalidades que criam entidades e contratos, atravessam módulos ou tocam integração, segurança ou desempenho.

Funcionalidade: `$ARGUMENTS`

## 1. Preparar

1. Identifique o `<slug>`: o argumento; se vazio, o nome da branch atual quando houver `.claude/changes/<branch>/`; se ainda ambíguo, liste as changes em `.claude/changes/` e pergunte.
2. Leia `.claude/changes/<slug>/spec.md`. Se não existir, ou se "Questões em aberto" não estiver vazio, pare e mande a pessoa para `/code-flow:discovery`.
3. Se a spec diz "Arquitetura: dispensável", diga isso e pergunte se a pessoa quer mesmo esta etapa ou prefere ir direto ao `/code-flow:planejamento <slug>`.
4. Carregue as ADRs de `docs/adr/` (todas; se forem muitas, títulos e status de todas e o conteúdo das que tocam o assunto) e o que houver em `docs/arquitetura/`.
5. Estude o código que a funcionalidade vai tocar, com subagentes de exploração para a busca ampla e leitura direta dos arquivos centrais. Você precisa saber, com caminhos reais: os padrões que o projeto já usa para esse tipo de coisa, os módulos afetados, os pontos de extensão, e como funcionalidades parecidas foram feitas.

## 2. Entrevistar

Leia `${CLAUDE_PLUGIN_ROOT}/comum/entrevista.md` e siga o método à risca.

Na arquitetura, a árvore cobre estes ramos. Visite todos; descarte em voz alta os que não se aplicam:

- **Encaixe**: em que módulos e camadas a funcionalidade entra; o que é novo e o que é alteração.
- **Modelo de dados**: entidades, campos, relações, migrações e o destino dos dados existentes.
- **Contratos**: endpoints, eventos, mensagens, assinaturas públicas; formato de entrada, saída e erro.
- **Fluxo**: o caminho de uma requisição ou ação de ponta a ponta, incluindo falhas.
- **Interface**: componentes, rotas e estado de tela, quando a spec tem tela.
- **Dependências**: bibliotecas ou serviços novos — só quando o que existe não resolve.
- **Transversais**: autenticação e autorização, validação, erros, logs, desempenho, concorrência.
- **Testes**: que níveis de teste cobrem o quê, e o que precisa existir para a validação automática conseguir exercitar a funcionalidade.
- **Riscos**: o que pode dar errado e o que seria difícil de desfazer.

Princípios ao recomendar:

- Siga os padrões que o projeto já tem. Um padrão novo precisa de um motivo que a pessoa aceite.
- Proponha a solução mais simples que atende à spec. Não desenhe para requisitos que ninguém pediu.
- Uma ADR existente é decisão tomada: aplique-a. Se a melhor solução a contraria, aponte o conflito e pergunte se ela deve ser substituída.

## 3. ADRs

Decisões com efeito além desta funcionalidade — um padrão novo, uma biblioteca nova, uma mudança de estrutura, uma regra que outras partes terão de seguir — viram ADR em `docs/adr/`, com o aceite da pessoa. Use o formato e a numeração das ADRs existentes; se não houver nenhuma, o formato descrito na skill `discovery` (`docs/adr/NNNN-titulo.md`, status "proposta").

Decisões locais à funcionalidade ficam só no `arquitetura.md`.

## 4. Gravar

Só depois de a pessoa confirmar o entendimento, grave `.claude/changes/<slug>/arquitetura.md`:

```md
# Arquitetura: <Nome da funcionalidade>

- Slug: <slug>
- Data: AAAA-MM-DD

## Visão geral

A solução em um parágrafo e, se ajudar, um diagrama em texto do fluxo.

## Componentes

Para cada módulo ou arquivo afetado: caminho real, se é novo ou alterado, e a responsabilidade.

## Modelo de dados

Entidades, campos, relações, migrações.

## Contratos

Endpoints, eventos e assinaturas públicas, com entrada, saída e erros.

## Fluxos

Os caminhos principais e os de falha, passo a passo.

## Interface

(Só quando a spec tem tela.) Rotas, componentes e estado.

## Testes

O que será testado em cada nível e como exercitar a funcionalidade localmente (comandos, e a URL e o comando para subir a aplicação quando há tela).

## Decisões

Uma linha por decisão: `P<n> — <decisão> — <motivo>`. Link para as ADRs criadas ou aplicadas.

## Riscos

## Mapa spec → solução

Para cada comportamento da spec (C1, C2…), os componentes que o atendem.

## Questões em aberto

Vazio quando a arquitetura está pronta para o planejamento.
```

Cite caminhos reais do repositório. Descreva estruturas e contratos; não escreva a implementação.

Mostre o caminho do arquivo e peça a aprovação. Ajuste o que a pessoa pedir.

## 5. Próximo passo

Com a arquitetura aprovada, a próxima etapa é o planejamento. Pergunte: **"Sigo para a próxima etapa agora?"**

- Se a pessoa aceitar, invoque a skill `code-flow:planejamento` com o `<slug>` como argumento, nesta mesma conversa. Não refaça nela a leitura e a exploração que você já fez aqui.
- Se recusar, deixe o comando `/code-flow:planejamento <slug>` para ela rodar depois e lembre que um `/clear` antes reduz o consumo de tokens: a spec e a arquitetura gravadas carregam tudo o que o planejamento precisa.
