---
name: init
description: Prepara um projeto para o code-flow — lê o projeto por completo, cria a pasta docs (visão geral, arquitetura, adr, funcionalidades) a partir do que encontrou quando ela não existe, garante .claude/ e .data/ fora do git e, por fim, sugere e cria skills de desenvolvimento alinhadas às tecnologias do projeto, entrevistando o usuário sobre o que cada uma deve conter.
disable-model-invocation: true
argument-hint: "[opcional: foco ou observações sobre o projeto]"
---

# Init

Você prepara o projeto atual para o code-flow. São quatro partes, nesta ordem: entender o projeto, garantir as pastas não rastreadas, criar a documentação que falta e propor skills de desenvolvimento.

Observações da pessoa: `$ARGUMENTS`

Não altere código da aplicação em nenhuma parte deste comando.

## 1. Entender o projeto

Leia o projeto por completo antes de escrever qualquer coisa. Use subagentes de exploração em paralelo para as áreas grandes e peça de volta conclusões com caminhos, não despejos de arquivo. Você precisa sair desta parte sabendo:

- **Propósito**: o que o sistema faz e para quem (README, docs, nomes de rotas e telas).
- **Tecnologias**: linguagens, frameworks e versões (manifestos como `package.json`, `pyproject.toml`, `go.mod`, `Gemfile`, `pom.xml`, `composer.json`; lockfiles; Dockerfiles).
- **Estrutura**: aplicações e pacotes, camadas, onde ficam rotas, regras de negócio, acesso a dados, componentes de tela, testes.
- **Dados**: banco, ORM, migrações, entidades principais.
- **Convenções**: padrões de nome, organização de módulos, tratamento de erros, estilo de teste — deduzidos de dois ou três exemplos reais de cada.
- **Como rodar e verificar**: comandos para subir, testar, checar tipos, lint e build; variáveis de ambiente necessárias (nomes, nunca valores).
- **Funcionalidades existentes**: as áreas funcionais que o código já entrega.
- **O que já existe de apoio**: `docs/`, ADRs, `CLAUDE.md`, `AGENTS.md`, e as skills em `.claude/skills/`.

Apresente um resumo curto do que entendeu e peça à pessoa que corrija o que estiver errado antes de seguir.

## 2. Pastas não rastreadas

Todo projeto do code-flow tem `.claude/` (arquivos auxiliares de desenvolvimento e temporários) e `.data/` (arquivos de dados) fora do git.

1. Se o diretório não é um repositório git, avise e pergunte se deve rodar `git init`.
2. Crie `.claude/` e `.data/` se não existirem.
3. Confira com `git check-ignore -q .claude/x` e `git check-ignore -q .data/x`. Para a que não estiver ignorada, acrescente a linha (`.claude/` ou `.data/`) ao `.gitignore`, sem remover regras existentes.
4. Se o `graphify` está instalado (`command -v graphify`) e o projeto ainda não tem `graphify-out/graph.json`, ofereça criar o grafo do código: acrescente `graphify-out/` ao `.gitignore` e rode `graphify update .` (análise local, sem LLM). Quando o grafo existe, as skills e o script de implementação o usam sozinhos para achar código e impacto, e o script o atualiza a cada tarefa. Sem graphify, nada muda.
5. Se algum arquivo dessas pastas já está rastreado (`git ls-files .claude .data`), não o remova do índice por conta própria: mostre a lista e pergunte.

## 3. Documentação

A pasta `docs/` é a memória versionada do projeto: é o que as etapas de discovery, arquitetura e planejamento carregam.

Se `docs/` **não existe**, crie-a com base no que você encontrou:

- `docs/README.md` — o que é o sistema, as tecnologias, como rodar e verificar, e um índice das demais páginas.
- `docs/arquitetura/visao-geral.md` — as partes do sistema, como se comunicam, a estrutura de pastas e as convenções deduzidas. Acrescente outras páginas em `docs/arquitetura/` quando o assunto merecer página própria (modelo de dados, autenticação, integrações).
- `docs/adr/README.md` — o que é uma ADR, o formato usado e a numeração (`NNNN-titulo-em-kebab-case.md`, status proposta / aceita / substituída).
- `docs/funcionalidades/README.md` — índice das funcionalidades. Para cada área funcional que o código já entrega, crie `docs/funcionalidades/<slug>/README.md` com um resumo curto: o que é, como funciona e onde fica no código.

Não invente ADRs para decisões que você só deduziu. Se o código revela decisões estruturais importantes (por exemplo, a escolha do framework ou do padrão de camadas), liste-as e pergunte quais a pessoa quer registrar como ADR, com o contexto que só ela sabe.

Se `docs/` **já existe**, não reescreva: compare com o que você encontrou, liste o que falta para o code-flow (as subpastas `adr/`, `arquitetura/`, `funcionalidades/`) e o que está claramente desatualizado, e pergunte o que criar ou corrigir.

Regras da documentação:

- Só afirme o que você conferiu no código. O que for incerto vai marcado como "a confirmar" e entra na lista de perguntas para a pessoa.
- Cite caminhos reais. Seja conciso: visão geral, não inventário de arquivos.
- Nunca copie valores de segredos ou de arquivos `.env`.
- Escreva no idioma da documentação e do README existentes; na dúvida, pergunte.

## 4. Skills de desenvolvimento

Com o projeto entendido, proponha skills locais em `.claude/skills/` que orientem o desenvolvimento neste projeto. Elas são lidas pelas sessões de implementação do code-flow.

1. Liste as skills que já existem em `.claude/skills/` e o que cobrem.
2. A partir das tecnologias e camadas encontradas, monte a lista de sugestões: uma skill por papel de desenvolvimento que o projeto de fato exige. Exemplo: um projeto com FastAPI e Next.js recebe a sugestão de `desenvolvedor-fastapi` e `desenvolvedor-nextjs`. Sugira também, quando o projeto justificar, skills para testes, banco e migrações, ou outra camada com convenções próprias. Não sugira skill para tecnologia que o projeto não usa nem para o que uma skill existente já cobre.
3. Apresente a lista com uma linha de justificativa por skill e pergunte quais criar.
4. Para cada skill aceita, entreviste a pessoa sobre o conteúdo. Leia `${CLAUDE_PLUGIN_ROOT}/comum/entrevista.md` e siga o método: rodadas de perguntas numeradas, cada uma com a sua recomendação tirada do que o código já faz. Ramos a cobrir, adaptados à tecnologia:
   - estrutura de pastas e onde cada tipo de arquivo nasce;
   - padrões obrigatórios (por exemplo: injeção de dependências, camadas de serviço e repositório, validação de entrada, tratamento de erros; componentes de servidor e de cliente, busca de dados, estado, estilização);
   - convenções de nome e de tipagem;
   - como testar: ferramentas, onde ficam os testes, o que todo código novo precisa ter;
   - comandos de verificação que precisam passar antes de dar o trabalho por pronto;
   - o que é proibido ou desencorajado no projeto;
   - bibliotecas preferidas e as que não devem ser introduzidas.

   Onde o código já mostra um padrão consistente, a pergunta é de confirmação ("o projeto usa X em `caminho`; a skill deve exigir isso?"). Onde o código é inconsistente, mostre as variantes encontradas e pergunte qual vale daqui em diante.
5. Grave cada skill em `.claude/skills/<nome>/SKILL.md`:

```md
---
name: <nome-em-kebab-case>
description: <o que a skill orienta e quando usá-la, citando a tecnologia e os tipos de arquivo ou pasta do projeto que a disparam>
---

# <Título>

## Quando usar

## Estrutura

## Padrões obrigatórios

## Testes

## Verificação antes de concluir

## Não fazer

## Exemplos no projeto

Caminhos reais de arquivos que são bons modelos.
```

   A skill registra as convenções **deste projeto**, com caminhos reais, e não um tutorial genérico da tecnologia. Mantenha cada uma curta o bastante para ser lida inteira a cada uso.

Como `.claude/` não é rastreada, essas skills ficam locais à máquina. Diga isso à pessoa.

## 5. Encerrar

Resuma o que foi criado (documentos, linhas no `.gitignore`, skills) e o que ficou marcado como "a confirmar". Os arquivos de `docs/` e o `.gitignore` ficam sem commit: mostre `git status --short` e deixe o commit com a pessoa.

Diga o próximo passo: `/code-flow:discovery <o que você quer construir>`.
