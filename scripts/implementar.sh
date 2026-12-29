#!/usr/bin/env bash
# code-flow — implementa uma funcionalidade planejada, sem supervisão.
#
# Para cada tarefa de .claude/changes/<slug>/plano.json:
#   desenvolvedor -> validador (somente leitura) -> validador de tela (se a tarefa tem tela) -> commit
# Cada papel roda numa sessão nova do Claude Code (`claude -p`). O commit é feito por este script,
# nunca pelo agente, e só da árvore exata que o validador aprovou.
# Depois da última tarefa: validação final da branch, revisão de segurança e complexidade,
# documentação em docs/funcionalidades/<slug> e remoção de .claude/changes/<slug>.
#
# O script para (código de saída 2) quando há desvio de fluxo: tarefa bloqueada, plano que não
# bate com o código, validador reprovando além do limite, achado grave de segurança na revisão,
# árvore alterada fora de hora ou falha de sessão. Rodar o mesmo comando de novo retoma de onde parou.
#
# Uso: implementar.sh [opções] <slug>
#
# Opções:
#   --projeto <dir>        raiz do repositório (padrão: diretório atual)
#   --modelo <id>          modelo repassado ao claude (padrão: o configurado no claude)
#   --max-tentativas <n>   ciclos desenvolvedor/validador por tarefa (padrão: 3)
#   --permissao <modo>     modo de permissão das sessões (padrão: auto)
#   --com-mcp              mantém os servidores MCP configurados (padrão: sessões sem MCP)
#   --sem-tela             não roda a validação no navegador (fica registrada como pulada)
#   --sem-revisao          não roda a revisão de segurança e complexidade
#   --espera-limite <min>  ao bater no limite de uso, espera e tenta de novo a cada 15 min, até
#                          este total de minutos (padrão: 300; 0 desliga a espera)
#   --teto-sessao <usd>    custo máximo de cada sessão, em dólares (padrão: sem teto)
#   --retomar              trata as alterações não commitadas como a implementação da próxima
#                          tarefa pendente e segue direto para a validação
#   --descartar            descarta as alterações não commitadas e refaz a tarefa pendente

set -uo pipefail

RAIZ_PLUGIN="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROMPTS="$RAIZ_PLUGIN/prompts"
SCHEMAS="$RAIZ_PLUGIN/schemas"

PROJETO="$PWD"
MODELO=""
MAX_TENTATIVAS=3
PERMISSAO="auto"
COM_MCP=0
SEM_TELA=0
SEM_REVISAO=0
ESPERA_LIMITE=300
TETO_SESSAO=""
RETOMAR=0
DESCARTAR=0
SLUG=""

uso() { sed -n '2,31p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

while [ $# -gt 0 ]; do
  case "$1" in
    --projeto) PROJETO="${2:?--projeto exige um diretório}"; shift 2 ;;
    --modelo) MODELO="${2:?--modelo exige um id}"; shift 2 ;;
    --max-tentativas) MAX_TENTATIVAS="${2:?--max-tentativas exige um número}"; shift 2 ;;
    --permissao) PERMISSAO="${2:?--permissao exige um modo}"; shift 2 ;;
    --com-mcp) COM_MCP=1; shift ;;
    --sem-tela) SEM_TELA=1; shift ;;
    --sem-revisao) SEM_REVISAO=1; shift ;;
    --espera-limite) ESPERA_LIMITE="${2:?--espera-limite exige minutos}"; shift 2 ;;
    --teto-sessao) TETO_SESSAO="${2:?--teto-sessao exige um valor em dólares}"; shift 2 ;;
    --retomar) RETOMAR=1; shift ;;
    --descartar) DESCARTAR=1; shift ;;
    -h|--help) uso; exit 0 ;;
    -*) echo "Opção desconhecida: $1" >&2; uso >&2; exit 1 ;;
    *) if [ -n "$SLUG" ]; then echo "Informe um único slug." >&2; exit 1; fi; SLUG="$1"; shift ;;
  esac
done

log() { printf '[%s] %s\n' "$(date '+%H:%M:%S')" "$*"; }
erro() { printf 'ERRO: %s\n' "$*" >&2; exit 1; }

[ -n "$SLUG" ] || { uso >&2; exit 1; }
case "$MAX_TENTATIVAS" in ''|*[!0-9]*|0) erro "--max-tentativas deve ser um inteiro maior que zero." ;; esac
case "$ESPERA_LIMITE" in ''|*[!0-9]*) erro "--espera-limite deve ser um número inteiro de minutos." ;; esac
case "$TETO_SESSAO" in *[!0-9.]*) erro "--teto-sessao deve ser um número, como 5 ou 2.50." ;; esac
[ "$RETOMAR" -eq 1 ] && [ "$DESCARTAR" -eq 1 ] && erro "Use --retomar ou --descartar, não os dois."
for comando in git jq claude; do
  command -v "$comando" >/dev/null 2>&1 || erro "Comando '$comando' não encontrado no PATH."
done

cd "$PROJETO" || erro "Não consegui entrar em $PROJETO."
RAIZ_GIT="$(git rev-parse --show-toplevel 2>/dev/null)" || erro "$PROJETO não é um repositório git."
[ "$RAIZ_GIT" = "$(pwd -P)" ] || erro "Rode a partir da raiz do repositório: $RAIZ_GIT"

CHANGE=".claude/changes/$SLUG"
PLANO="$CHANGE/plano.json"
EXEC="$CHANGE/execucao"
ESTADO="$EXEC/estado.json"

if [ ! -f "$PLANO" ]; then
  [ -d "docs/funcionalidades/$SLUG" ] && erro "Não há plano em $PLANO; docs/funcionalidades/$SLUG existe, então a funcionalidade parece já concluída."
  erro "Plano não encontrado em $PLANO. Rode a skill de planejamento antes."
fi

jq -e '
  (.slug | type == "string") and (.branch | type == "string") and
  (.tarefas | type == "array" and length > 0) and
  ([.tarefas[] | (.id | type == "string") and (.titulo | type == "string") and
    (.criterios | type == "array" and length > 0)] | all) and
  (([.tarefas[].id] | unique | length) == (.tarefas | length))
' "$PLANO" >/dev/null 2>&1 || erro "$PLANO é inválido: precisa de slug, branch e tarefas com id único, titulo e criterios."

[ "$(jq -r '.slug' "$PLANO")" = "$SLUG" ] || erro "O slug dentro de $PLANO não é '$SLUG'."

for pasta in .claude .data; do
  git check-ignore -q "$pasta/x" || erro "'$pasta/' não está no .gitignore. O code-flow exige .claude/ e .data/ não rastreadas."
done

BRANCH_PLANO="$(jq -r '.branch' "$PLANO")"
BRANCH_ATUAL="$(git rev-parse --abbrev-ref HEAD)"
[ "$BRANCH_ATUAL" = "$BRANCH_PLANO" ] || erro "A branch atual é '$BRANCH_ATUAL', o plano pede '$BRANCH_PLANO'. Rode: git switch $BRANCH_PLANO"

TIPO="$(jq -r '.tipo // "funcionalidade"' "$PLANO")"

# Grafo do código (graphify), opcional: só entra quando já existe no projeto e está fora do git.
GRAFO=0
if command -v graphify >/dev/null 2>&1 && [ -f graphify-out/graph.json ] && git check-ignore -q graphify-out/x; then GRAFO=1; fi
atualizar_grafo() { [ "$GRAFO" -eq 1 ] && graphify update . >/dev/null 2>&1; return 0; }

TEM_TELA_NO_PLANO="$(jq '[.tarefas[] | select(.tem_tela == true)] | length' "$PLANO")"
if [ "$TEM_TELA_NO_PLANO" -gt 0 ] && [ "$SEM_TELA" -eq 0 ]; then
  command -v browser-harness >/dev/null 2>&1 || erro "O plano tem tarefas com tela e o 'browser-harness' não está no PATH. Instale-o ou use --sem-tela."
  jq -e '.app.url | type == "string"' "$PLANO" >/dev/null 2>&1 || erro "O plano tem tarefas com tela, mas falta 'app.url' em $PLANO."
fi

OPCOES=""
[ -n "$MODELO" ] && OPCOES="$OPCOES --modelo $MODELO"
[ "$MAX_TENTATIVAS" != "3" ] && OPCOES="$OPCOES --max-tentativas $MAX_TENTATIVAS"
[ "$PERMISSAO" != "auto" ] && OPCOES="$OPCOES --permissao $PERMISSAO"
[ "$COM_MCP" -eq 1 ] && OPCOES="$OPCOES --com-mcp"
[ "$SEM_TELA" -eq 1 ] && OPCOES="$OPCOES --sem-tela"
[ "$SEM_REVISAO" -eq 1 ] && OPCOES="$OPCOES --sem-revisao"
[ "$ESPERA_LIMITE" != "300" ] && OPCOES="$OPCOES --espera-limite $ESPERA_LIMITE"
[ -n "$TETO_SESSAO" ] && OPCOES="$OPCOES --teto-sessao $TETO_SESSAO"
COMANDO="cd \"$RAIZ_GIT\" && bash \"$RAIZ_PLUGIN/scripts/implementar.sh\"$OPCOES"

mkdir -p "$EXEC/capturas"
if [ ! -f "$ESTADO" ]; then
  jq -n --arg base "$(git rev-parse HEAD)" '{base: $base, tarefas: {}, final: null, custo_usd: 0}' > "$ESTADO"
fi

SUMIDAS="$(jq -r --slurpfile p "$PLANO" '[.tarefas | to_entries[] | select(.value.status == "concluida") | .key] - [$p[0].tarefas[].id] | join(", ")' "$ESTADO")"
[ -z "$SUMIDAS" ] || erro "Tarefas já concluídas sumiram de $PLANO: $SUMIDAS. Um replanejamento não pode remover nem renomear tarefas concluídas."

estado() { # estado <args do jq...>  — aplica o filtro e regrava o estado
  local tmp="$ESTADO.tmp"
  if jq "$@" "$ESTADO" > "$tmp"; then mv "$tmp" "$ESTADO"; else rm -f "$tmp"; erro "Falha ao atualizar $ESTADO."; fi
}

# Hash da árvore de trabalho inteira (rastreados + novos, respeitando o .gitignore), sem tocar no
# índice real. É o que garante: implementado = validado = commitado.
impressao() {
  local idx="$EXEC/.indice"
  cp "$(git rev-parse --git-dir)/index" "$idx" 2>/dev/null || : > "$idx"
  GIT_INDEX_FILE="$idx" git add -A >/dev/null 2>&1
  GIT_INDEX_FILE="$idx" git write-tree
  rm -f "$idx"
}

sujo() { [ -n "$(git status --porcelain)" ]; }

# desvio <tarefa> <motivo> [detalhe] [comando para resolver] [retomada: auto|retomar|descartar]
# Grava o relatório, imprime o comando que resolve o desvio e o que retoma a execução, e sai.
desvio() {
  local tarefa="$1" motivo="$2" detalhe="${3:-}" resolver="${4:-}" modo="${5:-auto}" retomada nota=""
  [ -n "$resolver" ] || resolver="claude \"Leia $EXEC/desvio.md e me ajude a resolver o desvio de fluxo da funcionalidade $SLUG. Não faça commit.\""
  if [ "$modo" = "auto" ]; then
    if sujo; then modo="retomar"; else modo="nenhum"; fi
  fi
  case "$modo" in
    retomar)
      retomada="$COMANDO --retomar $SLUG"
      [ "$tarefa" = "final" ] || [ "$tarefa" = "revisao" ] || [ "$tarefa" = "encerramento" ] || nota="--retomar valida o que está na árvore de trabalho como a tarefa pendente. Para apagar as alterações e refazer a tarefa, troque por --descartar." ;;
    descartar) retomada="$COMANDO --descartar $SLUG" ;;
    *) retomada="$COMANDO $SLUG" ;;
  esac
  {
    echo "# Desvio de fluxo — $SLUG"
    echo
    echo "- Quando: $(date '+%Y-%m-%d %H:%M:%S')"
    echo "- Tarefa: $tarefa"
    echo "- Motivo: $motivo"
    echo "- Registros das sessões: $EXEC/"
    if [ -n "$detalhe" ]; then echo; echo "## Detalhe"; echo; echo "$detalhe"; fi
    echo
    echo "## Para resolver"
    echo
    echo '```bash'
    echo "$resolver"
    echo '```'
    echo
    echo "## Para retomar"
    echo
    echo '```bash'
    echo "$retomada"
    echo '```'
    [ -n "$nota" ] && { echo; echo "$nota"; }
  } > "$EXEC/desvio.md"
  printf -- '- [desvio] %s: %s\n' "$tarefa" "$motivo" >> "$EXEC/desvios.log"
  printf '\a'
  echo
  echo "=== DESVIO DE FLUXO ==="
  echo "Tarefa: $tarefa"
  echo "Motivo: $motivo"
  [ -n "$detalhe" ] && echo "$detalhe"
  echo
  echo "Para resolver:"
  echo "  $resolver"
  echo
  echo "Depois, para retomar:"
  echo "  $retomada"
  [ -n "$nota" ] && echo "  ($nota)"
  echo
  echo "Relatório: $EXEC/desvio.md"
  exit 2
}

# Verdadeiro quando a falha da sessão parece limite de uso ou sobrecarga temporária do serviço.
limite_de_uso() {
  cat "$1" "$1.err" 2>/dev/null | grep -qiE 'usage limit|rate limit|rate_limit|limit reached|hit your limit|limit will reset|limit resets|out of extra usage|overloaded|too many requests'
}

# sessao <tarefa> <papel> <registro> <resume-id ou ""> <ferramentas bloqueadas ou "">
# Lê o prompt de $EXEC/prompt.txt. Grava o JSON de resultado em <registro>.
sessao() {
  local tarefa="$1" papel="$2" registro="$3" retomada="$4" bloqueadas="$5" rc custo sid
  local esperado=0 intervalo="${FLOW_INTERVALO_LIMITE:-900}" inicio
  local args
  while :; do
    args=(-p --output-format json --permission-mode "$PERMISSAO"
          --json-schema "$(cat "$SCHEMAS/$papel.json")"
          --append-system-prompt "$(cat "$PROMPTS/$papel.md")")
    [ -n "$MODELO" ] && args+=(--model "$MODELO")
    [ -n "$TETO_SESSAO" ] && args+=(--max-budget-usd "$TETO_SESSAO")
    [ "$COM_MCP" -eq 0 ] && args+=(--strict-mcp-config)
    [ -n "$retomada" ] && args+=(--resume "$retomada")
    [ -n "$bloqueadas" ] && args+=(--disallowedTools "$bloqueadas")

    log "  $papel: sessão iniciada"
    inicio="$(date +%s)"
    claude "${args[@]}" < "$EXEC/prompt.txt" > "$registro" 2> "$registro.err"
    rc=$?
    if [ "$rc" -eq 0 ] && jq -e '.is_error == false and (.structured_output | type == "object")' "$registro" >/dev/null 2>&1; then
      break
    fi
    custo="$(jq -r '.total_cost_usd // 0' "$registro" 2>/dev/null)"
    estado --argjson c "${custo:-0}" '.custo_usd += $c'
    if [ "$ESPERA_LIMITE" -gt 0 ] && [ "$esperado" -lt "$((ESPERA_LIMITE * 60))" ] && limite_de_uso "$registro"; then
      log "  $papel: limite de uso atingido; nova tentativa em $((intervalo / 60)) min (já esperei $((esperado / 60)) de $ESPERA_LIMITE min)"
      sleep "$intervalo"
      esperado=$((esperado + intervalo))
      # O desenvolvedor continua a mesma sessão, para não refazer o que já fez.
      sid="$(jq -r '.session_id // empty' "$registro" 2>/dev/null)"
      if [ "$papel" = "desenvolvedor" ] && [ -n "$sid" ]; then
        retomada="$sid"
        echo "A sessão foi interrompida pelo limite de uso. Continue a tarefa de onde parou e reporte ao final." > "$EXEC/prompt.txt"
      fi
      continue
    fi
    desvio "$tarefa" "a sessão do $papel falhou (código $rc)" \
      "$(jq -r '.result // empty' "$registro" 2>/dev/null | head -c 2000)
Registro: $registro (erros em $registro.err)
Se foi limite de uso, espere a janela renovar antes de retomar. Se foi o teto de custo da sessão, aumente --teto-sessao." \
      "tail -n 20 \"$registro.err\"; jq -r '.result // empty' \"$registro\""
  done
  custo="$(jq -r '.total_cost_usd // 0' "$registro")"
  estado --argjson c "$custo" '.custo_usd += $c'
  jq -cn --arg t "$tarefa" --arg p "$papel" --argjson c "$custo" --argjson d "$(( $(date +%s) - inicio ))" \
    '{tarefa: $t, papel: $p, custo_usd: $c, duracao_s: $d}' >> "$EXEC/sessoes.jsonl"
  log "  $papel: sessão concluída (US\$ $(jq -n --argjson c "$custo" '$c * 100 | round / 100'))"
}

campo() { jq -r "$2" "$1"; } # campo <registro> <filtro jq sobre o resultado>

conferir_head() { # conferir_head <tarefa> <papel> <head esperado>
  [ "$(git rev-parse HEAD)" = "$3" ] || desvio "$1" "o $2 alterou o histórico do git (commit, reset ou troca de branch)" \
    "HEAD esperado: $3
HEAD atual: $(git rev-parse HEAD)
O comando abaixo desfaz os commits indevidos e mantém as alterações na árvore de trabalho." \
    "git switch $BRANCH_ATUAL && git reset --soft $3" retomar
}

contexto_change() {
  echo "Funcionalidade: $(jq -r '.funcionalidade // .slug' "$PLANO") (slug: $SLUG)"
  echo "Pasta da change: $CHANGE"
  echo "- Spec: $CHANGE/spec.md"
  [ -f "$CHANGE/arquitetura.md" ] && echo "- Arquitetura: $CHANGE/arquitetura.md"
  echo "- Plano: $PLANO"
  [ -d docs/adr ] && echo "- ADRs do sistema: docs/adr/"
  if [ "$GRAFO" -eq 1 ]; then
    echo "- Grafo do código: graphify-out/graph.json. Para achar código, prefira-o a uma busca ampla: graphify query \"<pergunta>\", graphify explain \"<símbolo>\" (vizinhos) e graphify affected \"<símbolo>\" (quem depende dele). Confirme no arquivo o que for usar."
  fi
  echo
}

# --- Árvore suja no início -------------------------------------------------

PULAR_DEV=0
if sujo; then
  if [ "$DESCARTAR" -eq 1 ]; then
    log "Descartando alterações não commitadas."
    git reset -q --hard HEAD && git clean -fdq
  elif [ "$RETOMAR" -eq 1 ]; then
    PULAR_DEV=1
  else
    git status --short
    erro "Há alterações não commitadas. Use --retomar (validar como a tarefa pendente) ou --descartar (apagar e refazer)."
  fi
fi

trap 'echo; echo "Interrompido. Rode o mesmo comando para retomar."; exit 130' INT TERM

log "code-flow: implementando '$SLUG' na branch '$BRANCH_ATUAL' (permissão: $PERMISSAO)"

# --- Tarefas -----------------------------------------------------------------

TOTAL="$(jq '.tarefas | length' "$PLANO")"
i=0
while [ "$i" -lt "$TOTAL" ]; do
  ID="$(jq -r ".tarefas[$i].id" "$PLANO")"
  TITULO="$(jq -r ".tarefas[$i].titulo" "$PLANO")"
  TEM_TELA="$(jq -r ".tarefas[$i].tem_tela // false" "$PLANO")"
  i=$((i + 1))

  if [ "$(jq -r --arg id "$ID" '.tarefas[$id].status // "pendente"' "$ESTADO")" = "concluida" ]; then
    log "Tarefa $ID já concluída — pulando."
    continue
  fi

  log "Tarefa $ID ($i/$TOTAL): $TITULO"
  TAREFA_JSON="$(jq ".tarefas[$((i - 1))]" "$PLANO")"
  HEAD_INICIO="$(git rev-parse HEAD)"
  SESSAO_DEV=""
  FEEDBACK=""
  MENSAGEM=""
  tentativa=1
  concluida=0

  while [ "$tentativa" -le "$MAX_TENTATIVAS" ]; do
    REG="$EXEC/$ID-$tentativa"

    # Desenvolvedor
    if [ "$PULAR_DEV" -eq 1 ]; then
      PULAR_DEV=0
      log "  retomando: as alterações atuais serão validadas como a tarefa $ID"
      ULTIMO_DEV="$(ls -t "$EXEC/$ID"-*-desenvolvedor.json 2>/dev/null | head -n 1)"
      [ -n "$ULTIMO_DEV" ] && MENSAGEM="$(jq -r '.structured_output.mensagem_commit // empty' "$ULTIMO_DEV" 2>/dev/null)"
    else
      if [ -n "$FEEDBACK" ] && [ -n "$SESSAO_DEV" ]; then
        {
          echo "A validação reprovou a tarefa $ID. Corrija os pontos abaixo, sem sair do escopo da tarefa, e reporte de novo."
          echo
          echo "$FEEDBACK"
        } > "$EXEC/prompt.txt"
      else
        {
          contexto_change
          echo "Implemente SOMENTE esta tarefa:"
          echo
          echo "$TAREFA_JSON"
          if [ -n "$FEEDBACK" ]; then
            echo
            echo "Uma tentativa anterior foi reprovada e descartada. Motivos:"
            echo
            echo "$FEEDBACK"
          fi
        } > "$EXEC/prompt.txt"
      fi
      sessao "$ID" desenvolvedor "$REG-desenvolvedor.json" "$SESSAO_DEV" ""
      conferir_head "$ID" desenvolvedor "$HEAD_INICIO"
      SESSAO_DEV="$(campo "$REG-desenvolvedor.json" '.session_id')"
      STATUS_DEV="$(campo "$REG-desenvolvedor.json" '.structured_output.status')"
      MENSAGEM="$(campo "$REG-desenvolvedor.json" '.structured_output.mensagem_commit // empty')"
      if [ "$STATUS_DEV" = "desvio" ]; then
        desvio "$ID" "o desenvolvedor reportou que o plano não bate com a realidade" \
          "$(campo "$REG-desenvolvedor.json" '.structured_output | (.motivo // .resumo // "")')
O comando abaixo abre o replanejamento: ajusta o plano preservando as tarefas concluídas e diz como retomar." \
          "claude \"Use a skill code-flow:replanejar para a funcionalidade $SLUG.\""
      elif [ "$STATUS_DEV" != "concluido" ]; then
        desvio "$ID" "o desenvolvedor reportou '$STATUS_DEV'" \
          "$(campo "$REG-desenvolvedor.json" '.structured_output | (.motivo // .resumo // "")')
O comando abaixo reabre a sessão do desenvolvedor para você decidir com ele o que fazer." \
          "claude --resume $SESSAO_DEV"
      fi
    fi

    atualizar_grafo
    ARVORE="$(impressao)"

    # Validador (somente leitura)
    {
      contexto_change
      echo "Valide SOMENTE esta tarefa, que o desenvolvedor diz ter concluído. As alterações estão na árvore de trabalho, ainda sem commit."
      echo
      if [ "$TOTAL" -eq 1 ]; then
        echo "Verificações: COMPLETAS. Esta é a única tarefa do plano e não haverá validação final da branch."
      else
        echo "Verificações: FOCADAS. A suíte completa roda na validação final da branch, depois da última tarefa."
      fi
      echo
      echo "$TAREFA_JSON"
      echo
      echo "Arquivos alterados (git status --short):"
      git status --short
    } > "$EXEC/prompt.txt"
    sessao "$ID" validador "$REG-validador.json" "" "Edit,Write,MultiEdit,NotebookEdit"
    conferir_head "$ID" validador "$HEAD_INICIO"
    [ "$(impressao)" = "$ARVORE" ] || desvio "$ID" "a árvore de trabalho mudou durante a validação" \
      "O validador é somente leitura; o que foi validado já não é o que está em disco.
Confira o que mudou; se as alterações forem indevidas, desfaça-as antes de retomar." \
      "git status --short && git diff" retomar

    VEREDITO="$(campo "$REG-validador.json" '.structured_output.veredito')"
    RECOMECAR="$(campo "$REG-validador.json" '.structured_output.recomenda_recomecar // false')"
    ORIGEM="validador"

    # Validador de tela (só depois da aprovação do validador)
    if [ "$VEREDITO" = "aprovado" ] && [ "$TEM_TELA" = "true" ]; then
      if [ "$SEM_TELA" -eq 1 ]; then
        log "  validação de tela pulada (--sem-tela)"
        estado --arg id "$ID" '.tarefas[$id].tela = "pulada"'
      else
        {
          contexto_change
          echo "Valide no navegador SOMENTE esta tarefa, já aprovada pelo validador de código."
          echo
          echo "$TAREFA_JSON"
          echo
          echo "Aplicação (campo app do plano):"
          jq '.app' "$PLANO"
          echo
          echo "Salve as capturas de tela em: $EXEC/capturas/ (prefixo $ID-$tentativa-)"
        } > "$EXEC/prompt.txt"
        sessao "$ID" validador-tela "$REG-validador-tela.json" "" "Edit,Write,MultiEdit,NotebookEdit"
        conferir_head "$ID" validador-tela "$HEAD_INICIO"
        [ "$(impressao)" = "$ARVORE" ] || desvio "$ID" "a árvore de trabalho mudou durante a validação de tela" \
          "O validador de tela é somente leitura; o que foi validado já não é o que está em disco.
Confira o que mudou; se as alterações forem indevidas, desfaça-as antes de retomar." \
          "git status --short && git diff" retomar
        VEREDITO="$(campo "$REG-validador-tela.json" '.structured_output.veredito')"
        RECOMECAR="false"
        ORIGEM="validador-tela"
        if [ "$VEREDITO" = "bloqueado" ]; then
          desvio "$ID" "o validador de tela não conseguiu testar no navegador" \
            "$(campo "$REG-validador-tela.json" '.structured_output.motivos | join("\n")')
Abra o Chrome e permita a depuração remota. Para seguir sem a validação de tela, acrescente
--sem-tela ao comando de retomada." \
            "browser-harness --doctor" retomar
        fi
        estado --arg id "$ID" '.tarefas[$id].tela = "aprovada"'
      fi
    fi

    if [ "$VEREDITO" = "aprovado" ]; then
      SHA=""
      if sujo; then
        git add -A
        [ "$(git write-tree)" = "$ARVORE" ] || desvio "$ID" "o conteúdo preparado para commit difere do que foi validado" \
          "Algo alterou arquivos entre a validação e o commit." "git status --short && git diff --cached --stat" retomar
        [ -n "$MENSAGEM" ] || MENSAGEM="feat($SLUG): $TITULO"
        printf '%s\n' "$MENSAGEM" > "$EXEC/commit.txt"
        git commit -q -F "$EXEC/commit.txt" 2> "$EXEC/commit.err" || desvio "$ID" "o git commit falhou (hook de pre-commit?)" \
          "A tarefa foi aprovada e está preparada no índice. Saída do git:
$(head -c 2000 "$EXEC/commit.err")" "" retomar
        SHA="$(git rev-parse HEAD)"
        [ "$(git rev-parse 'HEAD^{tree}')" = "$ARVORE" ] || log "  aviso: um hook alterou arquivos no commit; o commit difere do que foi validado"
        log "  commit $(git rev-parse --short HEAD): $(head -n 1 "$EXEC/commit.txt")"
      else
        log "  aprovada sem alterações (tarefa só de verificação) — nada a commitar"
      fi
      estado --arg id "$ID" --arg sha "$SHA" --argjson t "$tentativa" \
        '.tarefas[$id].status = "concluida" | .tarefas[$id].commit = $sha | .tarefas[$id].tentativas = $t'
      concluida=1
      break
    fi

    FEEDBACK="Reprovado pelo $ORIGEM:
$(campo "$REG-$ORIGEM.json" '.structured_output.motivos | map("- " + .) | join("\n")')"
    log "  reprovada pelo $ORIGEM (tentativa $tentativa de $MAX_TENTATIVAS)"
    tentativa=$((tentativa + 1))
    if [ "$tentativa" -le "$MAX_TENTATIVAS" ] && [ "$RECOMECAR" = "true" ]; then
      log "  o validador recomendou recomeçar: descartando a tentativa"
      git reset -q --hard HEAD && git clean -fdq
      SESSAO_DEV=""
    fi
  done

  [ "$concluida" -eq 1 ] || desvio "$ID" "reprovada em $MAX_TENTATIVAS tentativas" "$FEEDBACK
O comando abaixo reabre a sessão do desenvolvedor, com todo o histórico das tentativas.
Se o problema está no plano (critério impossível ou errado), use: claude \"Use a skill code-flow:replanejar para a funcionalidade $SLUG.\"" \
    "${SESSAO_DEV:+claude --resume $SESSAO_DEV}"
done

# --- Validação final -----------------------------------------------------------

BASE="$(jq -r '.base' "$ESTADO")"
REVISAO="$(jq -r '.revisao // "pendente"' "$ESTADO")"
# Correções feitas depois de a revisão reprovar ainda não passaram por nenhum validador.
if [ "$REVISAO" = "reprovada" ] && sujo; then estado '.final = null'; fi
if [ "$(jq -r '.final // "pendente"' "$ESTADO")" != "aprovado" ] && [ "$TOTAL" -eq 1 ] && [ "$REVISAO" != "reprovada" ] && ! sujo; then
  log "Validação final dispensada (plano de uma só tarefa, já validada com as verificações completas)"
  estado '.final = "aprovado"'
fi
if [ "$(jq -r '.final // "pendente"' "$ESTADO")" != "aprovado" ]; then
  log "Validação final da branch"
  HEAD_INICIO="$(git rev-parse HEAD)"
  ARVORE="$(impressao)"
  {
    contexto_change
    echo "Todas as tarefas do plano foram implementadas, validadas e commitadas."
    echo "Valide o resultado acumulado: git diff $BASE..HEAD"
    if sujo; then
      echo "Há também correções ainda não commitadas, feitas depois de uma reprovação da validação final ou da revisão de segurança. Elas fazem parte do que você valida: git status --short e git diff HEAD."
    fi
  } > "$EXEC/prompt.txt"
  sessao final validador-final "$EXEC/final-validador.json" "" "Edit,Write,MultiEdit,NotebookEdit"
  conferir_head final validador-final "$HEAD_INICIO"
  [ "$(impressao)" = "$ARVORE" ] || desvio final "a árvore de trabalho mudou durante a validação final" "" "git status --short && git diff" retomar
  if [ "$(campo "$EXEC/final-validador.json" '.structured_output.veredito')" != "aprovado" ]; then
    desvio final "a validação final reprovou a branch" \
      "$(campo "$EXEC/final-validador.json" '.structured_output.motivos | map("- " + .) | join("\n")')
Corrija na árvore de trabalho, sem commitar: a retomada valida de novo e commita a correção." \
      "claude \"A validação final da funcionalidade $SLUG reprovou a branch. Leia $EXEC/desvio.md e corrija os pontos apontados. Não faça commit.\"" retomar
  fi
  if sujo; then
    git add -A
    [ "$(git write-tree)" = "$ARVORE" ] || desvio final "o conteúdo preparado para commit difere do que foi validado" "" "git status --short" retomar
    AJUSTES="ajustes da validação final"
    [ "$REVISAO" = "reprovada" ] && AJUSTES="correções da revisão de segurança"
    git commit -q -m "fix($SLUG): $AJUSTES" 2> "$EXEC/commit.err" || desvio final "o git commit dos ajustes falhou" \
      "Saída do git:
$(head -c 2000 "$EXEC/commit.err")" "" retomar
    log "  commit $(git rev-parse --short HEAD): $AJUSTES"
  fi
  estado '.final = "aprovado"'
fi

# --- Revisão de segurança e complexidade ---------------------------------------

ACHADOS=""
if [ "$SEM_REVISAO" -eq 1 ]; then
  if [ "$REVISAO" != "aprovada" ]; then
    log "Revisão de segurança e complexidade pulada (--sem-revisao)"
    estado '.revisao = "pulada"'
    REVISAO="pulada"
  fi
elif [ "$REVISAO" != "aprovada" ]; then
  log "Revisão de segurança e complexidade"
  HEAD_INICIO="$(git rev-parse HEAD)"
  ARVORE="$(impressao)"
  {
    contexto_change
    echo "A funcionalidade foi implementada e aprovada na validação final."
    echo "Revise a segurança e a complexidade do que a branch introduziu: git diff $BASE..HEAD"
  } > "$EXEC/prompt.txt"
  sessao revisao revisor "$EXEC/revisao.json" "" "Edit,Write,MultiEdit,NotebookEdit"
  conferir_head revisao revisor "$HEAD_INICIO"
  [ "$(impressao)" = "$ARVORE" ] || desvio revisao "a árvore de trabalho mudou durante a revisão" "" "git status --short && git diff" retomar
  GRAVES="$(campo "$EXEC/revisao.json" '.structured_output.achados // [] | map(select(.categoria == "seguranca" and .severidade == "grave"))
    | map("- " + .local + ": " + .descricao + (if .sugestao then "\n  Sugestão: " + .sugestao else "" end)) | join("\n")')"
  if [ -n "$GRAVES" ]; then
    estado '.revisao = "reprovada"'
    desvio revisao "a revisão encontrou problema grave de segurança" \
      "$GRAVES
Corrija na árvore de trabalho, sem commitar: a retomada valida a correção, commita e revisa de novo.
Se o achado for falso positivo, retome sem alterar nada, acrescentando --sem-revisao ao comando." \
      "claude \"A revisão de segurança da funcionalidade $SLUG encontrou problemas graves. Leia $EXEC/desvio.md e corrija os pontos apontados. Não faça commit.\"" retomar
  fi
  estado '.revisao = "aprovada"'
  REVISAO="aprovada"
fi
if [ "$REVISAO" = "aprovada" ] && [ -f "$EXEC/revisao.json" ]; then
  ACHADOS="$(campo "$EXEC/revisao.json" '.structured_output.achados // []
    | map("- [" + .categoria + ", " + .severidade + "] " + .local + ": " + .descricao + (if .sugestao then " Sugestão: " + .sugestao else "" end)) | join("\n")')"
  N_ACHADOS="$(campo "$EXEC/revisao.json" '.structured_output.achados // [] | length')"
  log "  revisão: $N_ACHADOS achado(s), nenhum grave de segurança"
fi

# --- Encerramento: documentação e limpeza ---------------------------------------

log "Encerramento: documentação"
HEAD_INICIO="$(git rev-parse HEAD)"
{
  contexto_change
  echo "Diferença completa: git diff $BASE..HEAD"
  if [ "$TIPO" = "correcao" ]; then
    echo "Esta change é uma CORREÇÃO, implementada e validada. Não crie docs/funcionalidades/$SLUG/."
    echo "Atualize só a documentação existente que a correção tornou desatualizada. Se a funcionalidade afetada tem README em docs/funcionalidades/, registre nele, em uma ou duas linhas, o que foi corrigido. Se nada precisa mudar, não altere nada."
  else
    echo "A funcionalidade foi implementada e aprovada na validação final."
    echo "Documente-a em docs/funcionalidades/$SLUG/README.md."
  fi
  if [ -n "$ACHADOS" ]; then
    echo
    echo "A revisão de segurança e complexidade deixou estes achados, que não impediram a conclusão. Registre-os na seção \"Pontos de atenção da revisão\" do README da funcionalidade (numa correção, no README da funcionalidade afetada, se existir):"
    echo
    echo "$ACHADOS"
  fi
} > "$EXEC/prompt.txt"
sessao encerramento encerramento "$EXEC/encerramento.json" "" ""
conferir_head encerramento encerramento "$HEAD_INICIO"
if [ "$TIPO" != "correcao" ]; then
  [ -f "docs/funcionalidades/$SLUG/README.md" ] || desvio encerramento "docs/funcionalidades/$SLUG/README.md não foi criado" "" "jq -r '.result // empty' \"$EXEC/encerramento.json\"" descartar
fi
ALTERADOS="$(git status --porcelain | cut -c4- | grep -v '^docs/' || true)"
[ -z "$ALTERADOS" ] || desvio encerramento "o encerramento alterou arquivos fora de docs/" "$ALTERADOS
A retomada com --descartar apaga o que o encerramento escreveu e o refaz." "git status --short" descartar

if sujo; then
  git add -A
  MENSAGEM="$(campo "$EXEC/encerramento.json" '.structured_output.mensagem_commit // empty')"
  [ -n "$MENSAGEM" ] || MENSAGEM="docs($SLUG): atualiza a documentação"
  printf '%s\n' "$MENSAGEM" > "$EXEC/commit.txt"
  git commit -q -F "$EXEC/commit.txt" 2> "$EXEC/commit.err" || desvio encerramento "o git commit da documentação falhou" \
    "Saída do git:
$(head -c 2000 "$EXEC/commit.err")" "" retomar
else
  log "  nenhuma documentação precisou mudar"
fi

# Atritos da execução (reprovações, problemas apontados, desvios), guardados fora da pasta da
# change para a skill code-flow:aprender. Sem sessão extra: é só extração dos registros.
ATRITOS=""
for registro in "$EXEC"/*.json; do
  [ -f "$registro" ] || continue
  nome="$(basename "$registro" .json)"
  [ "$nome" = "estado" ] && continue
  trecho="$(jq -r --arg n "$nome" '.structured_output // {} | [
      (if .veredito == "reprovado" then (.motivos // [])[] | select(test(": aprovado") | not) | "- [reprovação, " + $n + "] " + . else empty end),
      ((.problemas // [])[] | "- [problema, " + $n + "] " + .)
    ] | join("\n")' "$registro" 2>/dev/null)"
  [ -n "$trecho" ] && ATRITOS="$ATRITOS$trecho
"
done
[ -f "$EXEC/desvios.log" ] && ATRITOS="$ATRITOS$(cat "$EXEC/desvios.log")
"
APRENDIZADOS=""
if [ -n "$ATRITOS" ]; then
  APRENDIZADOS=".claude/aprendizados/$SLUG.md"
  mkdir -p .claude/aprendizados
  {
    echo "# Atritos da implementação — $SLUG"
    echo
    echo "- Concluída em: $(date '+%Y-%m-%d')"
    echo "- Origem de cada linha: <tarefa>-<tentativa>-<papel>"
    echo
    printf '%s' "$ATRITOS"
  } > "$APRENDIZADOS"
fi

CUSTO="$(jq -r '.custo_usd * 100 | round / 100' "$ESTADO")"
COMMITS="$(git rev-list --count "$BASE..HEAD")"

# Números da entrega, uma linha por execução concluída, para a skill code-flow:aprender ver tendências.
POR_PAPEL="$(jq -cs 'group_by(.papel) | map({key: .[0].papel, value: {sessoes: length,
    custo_usd: (map(.custo_usd) | add * 100 | round / 100), duracao_min: (map(.duracao_s) | add / 60 | round)}}) | from_entries' \
  "$EXEC/sessoes.jsonl" 2>/dev/null)"
[ -n "$POR_PAPEL" ] || POR_PAPEL='{}'
REPROVACOES="$(cat "$EXEC"/*-validador.json "$EXEC"/*-validador-tela.json 2>/dev/null \
  | jq -s '[.[] | select(.structured_output.veredito == "reprovado")] | length' 2>/dev/null)"
N_DESVIOS="$(grep -c '' "$EXEC/desvios.log" 2>/dev/null)"
mkdir -p .claude/aprendizados
jq -cn --arg slug "$SLUG" --arg data "$(date '+%Y-%m-%d')" --arg tipo "$TIPO" --argjson tarefas "$TOTAL" \
  --argjson reprovacoes "${REPROVACOES:-0}" --argjson desvios "${N_DESVIOS:-0}" --argjson custo "$CUSTO" --argjson por_papel "$POR_PAPEL" \
  '{slug: $slug, data: $data, tipo: $tipo, tarefas: $tarefas, reprovacoes: $reprovacoes, desvios: $desvios, custo_usd: $custo, por_papel: $por_papel}' \
  >> .claude/aprendizados/historico.jsonl
rm -rf "$CHANGE"

echo
log "Concluído: '$SLUG' implementada na branch '$BRANCH_ATUAL'."
echo "  Commits: $COMMITS (git log --oneline $(git rev-parse --short "$BASE")..HEAD)"
[ "$TIPO" = "correcao" ] || echo "  Documentação: docs/funcionalidades/$SLUG/README.md"
case "$REVISAO" in
  aprovada) if [ -n "$ACHADOS" ]; then echo "  Revisão: $N_ACHADOS achado(s) não impeditivo(s):"; echo "$ACHADOS" | sed 's/^/    /'; else echo "  Revisão: sem achados."; fi ;;
  *) echo "  Revisão de segurança e complexidade: não executada (--sem-revisao)." ;;
esac
echo "  Custo reportado: US\$ $CUSTO"
echo "$POR_PAPEL" | jq -r 'to_entries[] | "    \(.key): \(.value.sessoes) sessão(ões), US$ \(.value.custo_usd), \(.value.duracao_min) min"'
echo "  A pasta $CHANGE foi removida. Nada foi enviado ao remoto."
if [ -n "$APRENDIZADOS" ]; then
  echo
  echo "A execução teve atritos (reprovações ou problemas apontados), guardados em $APRENDIZADOS."
  echo "Para transformá-los em ajustes nas skills do projeto:"
  echo "  claude \"Use a skill code-flow:aprender para $SLUG.\""
fi
if [ "$BRANCH_ATUAL" != "dev" ]; then
  if git show-ref -q --verify refs/heads/dev; then
    echo
    echo "Sugestão, quando quiser integrar à dev (o code-flow não faz isso por você):"
    echo "  git switch dev && git merge --no-ff $BRANCH_ATUAL"
    ATRAS="$(git rev-list --count HEAD..dev)"
    [ "$ATRAS" -gt 0 ] && echo "  A dev tem $ATRAS commit(s) que esta branch não tem: o merge pode pedir resolução de conflitos."
  elif git show-ref -q --verify refs/remotes/origin/dev; then
    echo
    echo "Sugestão, quando quiser integrar à dev (o code-flow não faz isso por você):"
    echo "  git switch -c dev --track origin/dev && git merge --no-ff $BRANCH_ATUAL"
  fi
fi
exit 0
