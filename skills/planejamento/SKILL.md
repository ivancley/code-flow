---
name: planejamento
description: Etapa de planejamento do code-flow — corta a funcionalidade em tarefas pequenas e verificáveis, com critérios de aceite testáveis, grava .claude/changes/<funcionalidade>/plano.json e entrega o comando de terminal que inicia a implementação sem supervisão. Use quando o usuário pedir para planejar ou quebrar a implementação em tarefas ("vamos planejar", "faz o plano", "quebra em tarefas"), depois do discovery (e da arquitetura, quando houver).
argument-hint: "[slug da funcionalidade]"
---

# Planejamento

Você conduz a última etapa interativa do code-flow: transformar a spec (e a arquitetura, quando houver) num plano que será executado **sem supervisão** por um script de terminal. Cada tarefa do plano será implementada por uma sessão de desenvolvedor, julgada por um validador independente e, se tiver tela, testada no navegador. Ninguém estará lá para tirar dúvidas: o que não estiver no plano não existe.

Funcionalidade: `$ARGUMENTS`

## 1. Preparar

1. Identifique o `<slug>`: o argumento; se vazio, o nome da branch atual quando houver `.claude/changes/<branch>/`; se ainda ambíguo, liste as changes e pergunte.
2. Leia `.claude/changes/<slug>/spec.md` e, se existir, `arquitetura.md`. Pare e devolva à etapa certa se:
   - a spec não existe ou tem "Questões em aberto" → `/code-flow:discovery`;
   - a spec diz "Arquitetura: recomendada" e não há `arquitetura.md` → avise e pergunte se a pessoa quer fazer a arquitetura antes ou seguir sem ela;
   - a arquitetura tem "Questões em aberto" → `/code-flow:arquitetura`.
3. Leia as ADRs de `docs/adr/` que tocam a funcionalidade.
4. Leia o código que será tocado, o suficiente para citar caminhos reais e arquivos vizinhos que sirvam de exemplo. Havendo `graphify-out/graph.json` e o `graphify` instalado, use `graphify query` e `graphify affected "<símbolo>"` para achar o código e quem depende dele antes de varrer arquivos. Descubra os comandos de verificação do projeto (testes, typecheck, lint, build) em `package.json`, `Makefile`, `pyproject.toml`, CI ou README.
5. Confira a branch: `git branch --show-current`. O plano registra a branch em que a implementação vai rodar. Se a branch atual não for a da funcionalidade, pergunte qual usar antes de gravar.

## 2. Cortar em tarefas

Regras, herdadas do planner do harny:

- **O menor plano viável.** Cada tarefa custa um ciclo inteiro de desenvolvedor e validador. Uma mudança coesa em poucos arquivos é UMA tarefa com vários critérios, não várias tarefas com um critério cada. Divida quando há unidades que podem ser validadas separadamente ou quando uma é pré-requisito real da outra. Nunca divida "por segurança".
- **Spec com "Tamanho: pequeno" vira uma tarefa só.** Se o código mostrar que não cabe em uma, diga isso à pessoa antes de dividir. Na aprovação, mostre junto o caminho da spec: ela ainda não foi aprovada em separado.
- **Cada tarefa cabe em uma sessão focada e é verificável sozinha.** Ao fim de cada tarefa o projeto continua íntegro: testes passando, nada pela metade.
- **Ordem de execução.** As tarefas rodam na ordem do arquivo, uma por vez. Pré-requisitos vêm antes.
- **Intenção, não implementação.** A tarefa diz O QUE fazer e COMO VERIFICAR. Não escreva o código na descrição. Cite decisões da arquitetura em vez de reinventá-las.
- **Critérios de aceite testáveis.** Cada critério é um comportamento, comando ou verificação concreta que um validador consegue executar sozinho e ver passar ou falhar: "`pytest tests/export` passa", "`GET /export?formato=csv` responde 200 com cabeçalho `text/csv`", "enviar o formulário com e-mail vazio mostra 'Informe o e-mail'". Nada de "funciona corretamente".
- **Caminhos completos.** Ao citar arquivos, use o caminho relativo à raiz do repositório.
- **Git não é tarefa.** Não crie tarefa de commit, push, merge ou PR: o script faz os commits. Também não crie tarefa de documentação da funcionalidade: o encerramento do script escreve `docs/funcionalidades/<slug>/`.
- **Vocabulário conferido.** Antes de copiar para um critério o nome de um método, mensagem de erro ou opção de biblioteca, confira a versão instalada.
- **Cobertura.** Todo comportamento da spec (C1, C2…) precisa estar coberto pelos critérios de alguma tarefa.

### Tarefas com tela

Marque `tem_tela: true` em toda tarefa que entrega ou altera algo visível numa tela. Depois que o validador aprovar o código, um segundo validador abre o navegador com o `browser-harness` e usa a tela. Para essas tarefas:

- escreva o `roteiro_tela`: os passos que uma pessoa faria para ver a tarefa funcionando, da URL inicial ao resultado esperado;
- preencha o campo `app` do plano com o comando que sobe a aplicação e a URL onde ela responde. Confira no projeto; se não der para descobrir, pergunte;
- se a tela exige login, registre em `app.observacoes` como entrar em ambiente local (usuário de teste, seed). O validador de tela não resolve senha desconhecida, MFA nem captcha.

Uma tarefa só de backend, cuja tela vem numa tarefa posterior, fica com `tem_tela: false`.

## 3. Gravar o plano

Grave `.claude/changes/<slug>/plano.json` exatamente neste formato (é lido por `jq` no script):

```json
{
  "funcionalidade": "Nome legível da funcionalidade",
  "slug": "<slug>",
  "branch": "<branch em que a implementação roda>",
  "resumo": "Uma ou duas frases sobre o que será entregue.",
  "verificacoes": ["comando de testes", "comando de typecheck", "comando de lint"],
  "app": {
    "subir": "comando que sobe a aplicação localmente",
    "url": "http://localhost:3000",
    "observacoes": "login de teste, seed, o que for preciso"
  },
  "tarefas": [
    {
      "id": "t1",
      "titulo": "Título curto no imperativo",
      "descricao": "O que fazer, onde (caminhos reais), que decisões da arquitetura ou ADRs se aplicam, e que arquivos vizinhos servem de exemplo.",
      "criterios": [
        "Critério de aceite verificável 1",
        "Critério de aceite verificável 2"
      ],
      "tem_tela": false,
      "roteiro_tela": []
    }
  ]
}
```

- `id`: únicos, na ordem de execução (`t1`, `t2`, …).
- `app`: obrigatório quando alguma tarefa tem `tem_tela: true`; omita quando nenhuma tem.
- `verificacoes`: os comandos de verificação que você encontrou; lista vazia se o projeto não tem.

Valide o arquivo depois de gravar: `jq -e '.tarefas | length > 0' .claude/changes/<slug>/plano.json`.

## 4. Aprovar

Apresente o plano em texto, não o JSON: para cada tarefa, id, título, os critérios e se tem tela. Mostre também o mapa "comportamento da spec → tarefas" para a pessoa conferir a cobertura. Peça a aprovação e ajuste o que ela pedir, regravando o arquivo.

## 5. Entregar o comando de implementação

Com o plano aprovado, confira as pré-condições que o script exige e resolva com a pessoa as que faltarem:

- `git check-ignore -q .claude/x && git check-ignore -q .data/x` — `.claude/` e `.data/` precisam estar no `.gitignore`;
- `git status --short` vazio — sem alterações não commitadas;
- a branch atual é a do campo `branch` do plano;
- `command -v jq` — o script usa `jq`;
- se há tarefa com tela: `command -v browser-harness`, e o Chrome aberto com a depuração remota permitida (`browser-harness --doctor` diagnostica).

Depois entregue o comando, pronto para copiar e colar num terminal, com os caminhos absolutos já resolvidos (substitua `${CLAUDE_PLUGIN_ROOT}` pelo caminho real e `<raiz>` pela raiz do repositório):

```bash
cd "<raiz>" && bash "${CLAUDE_PLUGIN_ROOT}/scripts/implementar.sh" <slug>
```

Explique em poucas linhas, junto do comando:

- o script roda uma sessão do Claude Code por papel (desenvolvedor, validador, validador de tela), commita cada tarefa aprovada e, ao final, faz a validação da branch (dispensada quando o plano tem uma só tarefa) e a revisão de segurança e complexidade, escreve `docs/funcionalidades/<slug>/` e apaga `.claude/changes/<slug>/`;
- ele consome tokens da conta da pessoa e não pede confirmação; as sessões rodam no modo de permissão `auto` (troque com `--permissao`);
- ele para sozinho quando há desvio de fluxo, grava o motivo em `.claude/changes/<slug>/execucao/desvio.md`, e rodar o mesmo comando de novo retoma de onde parou;
- se bater no limite de uso, ele espera e tenta de novo sozinho, por até 300 minutos (`--espera-limite`);
- ao final ele sugere, sem executar, o merge na `dev`;
- opções úteis: `--modelo <id>`, `--max-tentativas <n>`, `--teto-sessao <usd>`, `--sem-tela`, `--sem-revisao`, `--com-mcp`;
- nada é enviado ao remoto.

Não execute o script você mesmo: ele é para o terminal da pessoa.
