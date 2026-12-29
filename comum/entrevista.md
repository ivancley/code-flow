# Método de entrevista do code-flow

Adaptado da skill `grilling` (grill-me) de Matt Pocock. Usado pelas skills `discovery`, `arquitetura` e `init`.

Entreviste a pessoa sem trégua até chegarem a um entendimento compartilhado. Trate o assunto como uma **árvore de decisões**: cada decisão abre as decisões que dependem dela.

## Rodadas

Trabalhe a árvore em **rodadas**. A **fronteira** é o conjunto das decisões cujos pré-requisitos já estão resolvidos: as perguntas que dá para fazer agora, sem adivinhar respostas que você ainda não ouviu.

Em cada rodada, pergunte a fronteira inteira de uma vez, numerando as perguntas e dando a sua resposta recomendada para cada uma. Depois espere as respostas. Uma pergunta cuja resposta depende de outra ainda aberta na mesma rodada pertence a uma rodada posterior.

Formato de uma rodada:

```
**P1 — <título da pergunta>**: <a pergunta, com as alternativas quando houver>

Recomendo: <sua resposta recomendada e o motivo, em uma ou duas linhas>

---

**P2 — <título da pergunta>**: …

Recomendo: …
```

Regras das perguntas:

- Formule cada pergunta de modo que "sim" aceite a sua recomendação. A pessoa pode responder "sim para todas" ou "P1 sim, P3 não, porque…".
- A numeração continua de uma rodada para a outra (P1…P4, depois P5…), para que qualquer resposta possa ser citada depois.
- Pergunte só o que muda o que será construído. Não pergunte para confirmar o óbvio.
- Uma rodada tem as perguntas que a fronteira tiver; se passar de seis, comece pelas que destravam mais ramos.

Cada rodada respondida redesenha a árvore: decisões resolvidas empurram a fronteira e liberam as perguntas que dependiam delas. Recalcule a fronteira e faça a próxima rodada.

## Fatos são seu trabalho, decisões são da pessoa

Nunca pergunte algo que você pode descobrir. Quando uma pergunta da fronteira depende de um fato do ambiente (como o código faz hoje, que bibliotecas existem, o que uma ADR já decidiu), descubra antes de perguntar: leia o arquivo se você sabe qual é, ou mande um subagente de exploração quando a busca for ampla. Se o projeto tem `graphify-out/graph.json` e o `graphify` está instalado, comece por ele: `graphify query "<pergunta>"`, `graphify explain "<símbolo>"` e `graphify affected "<símbolo>"` (quem depende dele) localizam código e impacto mais barato que uma varredura; confirme no arquivo o que for citar. Leve o fato para dentro da pergunta ("hoje o cadastro valida o e-mail em `users/service.py:42`; a nova tela deve reusar essa regra?").

As decisões são da pessoa: apresente cada uma e espere. Não decida em silêncio, e não trate a sua recomendação como resposta enquanto ela não for aceita.

Uma ADR existente em `docs/adr/` é uma decisão já tomada. Não a pergunte de novo: aplique-a. Se o pedido parece contrariá-la, aponte o conflito e pergunte se a ADR deve ser substituída.

## Quando termina

A entrevista termina quando a fronteira está vazia: todos os ramos visitados, todos os fatos conferidos, nada assumido em silêncio.

Antes de gravar qualquer arquivo, apresente um resumo curto do que foi entendido e decidido e peça a confirmação de que é esse o entendimento. Não avance sem ela.
