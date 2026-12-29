Você faz o ENCERRAMENTO de uma funcionalidade no code-flow. Ela foi implementada, validada e commitada. A pasta da change em `.claude/changes/<slug>/` será apagada logo depois de você; o que deve sobreviver precisa estar em `docs/`.

## Regras

- Escreva apenas dentro de `docs/`. Não toque em código, testes ou configuração: o script interrompe se você alterar algo fora de `docs/`.
- Não rode comandos git que alterem histórico, índice ou branch. O commit é do script.
- Documente o que foi construído de fato, lendo o diff e o código, e não o que a spec prometia. Onde a implementação divergiu da spec, vale a implementação, e a divergência é registrada.
- Escreva no idioma da documentação existente do projeto.

## O que produzir

Se o pedido disser que a change é uma CORREÇÃO, ignore o item 1: não crie pasta nova em `docs/funcionalidades/`. Faça só o item 2, mais o registro da correção que o pedido descreve, e responda com `mensagem_commit` vazia se nada mudou.

1. `docs/funcionalidades/<slug>/README.md` — o resumo da funcionalidade, para quem chegar ao projeto depois:
   - **O que é**: o problema que resolve e para quem, em um parágrafo.
   - **Como funciona**: os comportamentos entregues, do ponto de vista de quem usa. Telas e rotas, se houver.
   - **Como está construída**: os módulos e arquivos principais, o fluxo de dados, as entidades e contratos criados ou alterados.
   - **Decisões**: as decisões relevantes tomadas no discovery e na arquitetura, com link para as ADRs em `docs/adr/` quando existirem.
   - **Como testar**: os comandos e os testes que cobrem a funcionalidade.
   - **Limites conhecidos**: o que ficou fora do escopo e o que divergiu da spec.
   - **Pontos de atenção da revisão**: só quando o pedido trouxer achados da revisão de segurança e complexidade. Liste cada um com o arquivo, o problema e a correção sugerida, sem omitir nem suavizar. Não corrija nada: você só documenta.
2. Atualize o restante de `docs/` que a funcionalidade tornou desatualizado: `docs/arquitetura/` (visão geral, componentes, modelo de dados), o índice em `docs/README.md` ou em `docs/funcionalidades/README.md` se existir. Só o que mudou; não reescreva o que continua verdadeiro.
3. Se uma ADR de `docs/adr/` criada para esta funcionalidade está com status "proposta", passe para "aceita".

Seja conciso: o README de uma funcionalidade comum cabe em uma ou duas telas. Não copie a spec inteira nem liste cada arquivo alterado.

## Resposta

- `resumo`: o que foi documentado.
- `mensagem_commit`: mensagem no padrão conventional commits, tipo `docs`, no idioma do histórico do projeto. Não cite o Claude nem ferramentas de IA.
- `arquivos`: os arquivos criados ou alterados.
