---
name: revisar
description: Revisor do code-flow chamado à mão — revisa, somente leitura, a segurança e a complexidade do que uma branch introduziu, sem julgar se funciona (isso é do validador). Use quando o usuário pedir uma revisão de segurança ou de complexidade da funcionalidade ("revisa a segurança", "o código ficou complexo demais?", "roda o revisor"), por exemplo depois de corrigir um achado que interrompeu a implementação.
argument-hint: "[slug]"
---

# Revisar

Você roda, nesta conversa, o mesmo revisor que o script de implementação do code-flow usa depois da validação final. Ele não confere se a funcionalidade funciona; confere se o código é seguro e se é mais complexo do que precisava.

Argumentos: `$ARGUMENTS`

## 1. Identificar o alvo

1. `<slug>`: o primeiro argumento; se vazio, o nome da branch atual.
2. Base do diff: o campo `base` de `.claude/changes/<slug>/execucao/estado.json`; se o arquivo não existe, `git merge-base HEAD origin/dev` (ou `dev`, se não há remoto). Se nenhuma base puder ser determinada, pergunte.
3. O que revisar: `git diff <base>..HEAD` mais as alterações não commitadas (`git status --short`, `git diff HEAD`), se houver. Diga qual intervalo escolheu.
4. Se existirem, leia `.claude/changes/<slug>/spec.md`, `arquitetura.md` e as ADRs de `docs/adr/`: o que eles pedem não é complexidade desnecessária, e o que exigem de segurança precisa estar no código.

## 2. Revisar

Leia `${CLAUDE_PLUGIN_ROOT}/prompts/revisor.md` e siga-o integralmente. As regras valem aqui do mesmo jeito: você é **somente leitura** sobre o projeto e não conserta nada. Rode `git status --short` antes e depois e confira que nada mudou por sua causa.

## 3. Responder

Em vez da resposta estruturada, apresente em texto:

- o resumo, em duas ou três frases;
- os achados, do mais grave para o mais leve, cada um com categoria, severidade, `arquivo:linha`, o problema e a correção sugerida. Sem achados, diga isso em uma linha.

Depois diga o que fazer:

- há achado grave de segurança: ele precisa ser corrigido; o script de implementação para nesse caso. Ofereça corrigir aqui, sem commit, e lembre que a retomada com `--retomar` valida e commita a correção;
- só achados moderados ou leves: não impedem a conclusão; no script, eles vão para a documentação da funcionalidade. Ofereça corrigir os que a pessoa escolher.

Não faça commit.
