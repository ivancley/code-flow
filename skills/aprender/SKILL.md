---
name: aprender
description: Aprendizado do code-flow — lê os atritos que o script de implementação registrou em .claude/aprendizados/ (reprovações do validador, problemas apontados pelos agentes, desvios) e propõe ajustes nas skills do projeto em .claude/skills/, aplicando só os que a pessoa aceitar. Use quando o usuário pedir para aproveitar o que as implementações ensinaram ("aplica os aprendizados", "melhora as skills do projeto", "o que as últimas execuções ensinaram").
argument-hint: "[slug | todos]"
---

# Aprender

Ao concluir uma funcionalidade, o script de implementação guarda em `.claude/aprendizados/<slug>.md` o que deu atrito: os motivos de cada reprovação e os problemas que os agentes apontaram. Você transforma isso em orientação duradoura nas skills do projeto, para que a próxima execução não tropece no mesmo ponto.

Alvo: `$ARGUMENTS`

## 1. Ler

1. Liste `.claude/aprendizados/*.md`, fora o `decisoes.md`. Sem arquivos, diga que não há o que aprender e pare. Se o argumento é um slug, leia só esse; senão, todos. O `escapes.md`, quando existe, lista defeitos que apareceram depois da entrega: leia sempre.
2. Leia `.claude/aprendizados/historico.jsonl`, se existir: uma linha por entrega, com tarefas, reprovações, desvios, custo e, por papel, sessões, custo e minutos. Procure tendências em vez de casos isolados: o papel que concentra o tempo ou o custo, reprovações por tarefa subindo, um validador que nunca reprova.
3. Leia `.claude/aprendizados/decisoes.md`, se existir: as propostas já aceitas e recusadas. Não proponha de novo o que foi recusado, a não ser que o atrito tenha voltado depois — e aí diga isso.
4. Liste as skills do projeto em `.claude/skills/` e leia as que tocam as tecnologias citadas nos atritos.

## 2. Separar o que ensina do que é ruído

Um atrito vira proposta quando é provável que se repita em outra funcionalidade:

- uma convenção do projeto que o desenvolvedor não seguiu e nenhuma skill menciona (onde ficam os testes, como nomear, que camada usar);
- um comando de verificação que faltou rodar, ou que precisa de um preparo que ninguém documentou;
- uma armadilha do ambiente (serviço que precisa estar de pé, seed, variável);
- o mesmo motivo de reprovação em mais de uma tarefa ou mais de uma funcionalidade;
- um defeito do `escapes.md` — é o sinal mais forte: passou por todos os validadores. A proposta responde o que teria feito a validação pegar.

Não vira proposta: defeito pontual daquela tarefa, critério mal escrito daquele plano, falha de sessão, limite de uso.

Confira cada candidato contra o código antes de propor: o padrão que você vai escrever na skill é mesmo o que o projeto faz?

## 3. Propor

Para cada proposta, mostre:

- o atrito de origem (funcionalidade, tarefa, o motivo registrado);
- a skill que seria alterada, ou a skill nova que seria criada, e a seção;
- o texto exato a acrescentar ou trocar.

Prefira acrescentar uma linha a uma skill existente a criar uma skill nova. Escreva a regra com o motivo, de forma que sirva a qualquer tarefa futura, sem citar a funcionalidade que a originou. Se o atrito é sobre o projeto e não sobre uma tecnologia (ambiente, comandos), o lugar pode ser `CLAUDE.md` ou `docs/`: proponha ali.

Dois tipos de proposta vão além das skills do projeto:

- **O próprio code-flow.** Quando o atrito é do fluxo e não do projeto (o planejamento deixou passar critério que não dá para verificar, um prompt de validador exige o que não devia, uma etapa custa muito e não encontra nada), proponha a mudança no arquivo do plugin em `${CLAUDE_PLUGIN_ROOT}`. Edite só se for uma cópia local do repositório do plugin; se estiver no cache de plugins do Claude Code, apresente o texto para a pessoa levar ao repositório.
- **Retirar.** Melhorar também é tirar: uma regra de skill que o código já não segue, ou, pelo histórico, uma etapa que não reprova nada há muitas entregas e pode ser desligada por opção (`--sem-tela`, `--sem-revisao`). Mostre os números que sustentam.

Pergunte quais aplicar. Sem propostas, diga isso em uma linha.

## 4. Aplicar

1. Edite só o que foi aceito.
2. Registre cada proposta em `.claude/aprendizados/decisoes.md`, uma linha: data, aceita ou recusada, o arquivo alvo e a regra em poucas palavras.
3. Apague de `.claude/aprendizados/` os arquivos de atritos já tratados por inteiro (aceitos ou recusados): pergunte antes. O `historico.jsonl` e o `decisoes.md` ficam. O que ficou pendente permanece.
4. Resuma o que mudou, com os caminhos.

As skills em `.claude/skills/` não são rastreadas pelo git quando `.claude/` está no `.gitignore`: as mudanças valem nesta máquina. Não faça commit.
