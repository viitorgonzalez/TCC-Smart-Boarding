#!/usr/bin/env bash
# Testes dos scripts de cobertura (gate de queda + medicoes). Roda no CI e no
# Git Bash do Windows: bash scripts/tests/coverage-scripts.test.sh
set -uo pipefail
export LC_ALL=C

RAIZ="$(cd "$(dirname "$0")/../.." && pwd)"
COMPARE="$RAIZ/scripts/coverage-compare.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

passou=0; falhou=0
ok()    { passou=$((passou + 1)); echo "ok   $1"; }
falha() { falhou=$((falhou + 1)); echo "FAIL $1: $2"; }

# compara NOME ANTERIOR ATUAL EXIT_ESPERADO [TRECHO_ESPERADO_NO_STDOUT]
compara() {
  local nome="$1" esperado="$3" trecho="${5:-}"
  printf '%b\n' "$2" > "$TMP/ant"
  printf '%b\n' "$4" > "$TMP/atu"
  local saida code
  saida="$(bash "$COMPARE" "$TMP/ant" "$TMP/atu" 2>&1)"; code=$?
  if [ "$code" -ne "$esperado" ]; then falha "$nome" "exit $code, esperado $esperado: $saida"; return; fi
  if [ -n "$trecho" ] && [[ "$saida" != *"$trecho"* ]]; then falha "$nome" "sem '$trecho' em: $saida"; return; fi
  ok "$nome"
}

# ---- coverage-compare.sh ----
t_compare() {
  compara compare_igual_passa                 "x=10/20"           0 "x=10/20"
  compara compare_subida_passa                "x=10/20"           0 "x=11/20" "| x | 50.0% | 55.0% | +5.0 p.p. |"
  compara compare_queda_reprova               "x=10/20"           1 "x=9/20"  "❌"
  compara compare_queda_invisivel_no_arredondamento_reprova "x=5000/10000" 1 "x=5000/10001"
  compara compare_mais_linhas_mesma_razao_passa "x=10/20"         0 "x=20/40"
  compara compare_metrica_ausente_e_erro      "x=1/2"             2 "x=1/2\ny=1/2"
  compara compare_total_zero_e_erro           "x=1/2"             2 "x=0/0"
  compara compare_varias_uma_cai_reprova      "a=1/2\nb=1/2"      1 "a=2/2\nb=0/2"
}

# ---- app: coverage-lib.sh / coverage-measure.sh / coverage-gate.sh ----
APP_SCRIPTS="$RAIZ/smartboarding_app/scripts"

lcov_fixture() { # $1 = separador de caminho
  local s="$1"
  cat <<LCOV
SF:lib${s}core${s}providers${s}a.dart
DA:1,1
LF:10
LH:8
end_of_record
SF:lib/features/x/services/b.dart
LF:10
LH:5
end_of_record
SF:lib${s}features${s}x${s}screens${s}c.dart
LF:20
LH:2
end_of_record
LCOV
}

t_app() {
  lcov_fixture '\' > "$TMP/win.info"
  lcov_fixture '/' > "$TMP/posix.info"
  local saida_win saida_posix
  saida_win="$(bash "$APP_SCRIPTS/coverage-measure.sh" "$TMP/win.info" 2>&1)"
  if [ "$saida_win" = "$(printf 'app_global=15/40\napp_logica=13/20')" ]; then
    ok app_measure_normaliza_barras
  else
    falha app_measure_normaliza_barras "$saida_win"
  fi
  saida_posix="$(bash "$APP_SCRIPTS/coverage-measure.sh" "$TMP/posix.info" 2>&1)"
  if [ "$saida_posix" = "$saida_win" ]; then
    ok app_measure_mesmo_resultado_com_barra_normal
  else
    falha app_measure_mesmo_resultado_com_barra_normal "$saida_posix"
  fi
  local saida code
  saida="$(MIN_FILES=1 MIN_PCT=0 MIN_LOGIC_PCT=0 bash "$APP_SCRIPTS/coverage-gate.sh" "$TMP/win.info" 2>&1)"; code=$?
  if [ "$code" -eq 0 ] && [[ "$saida" == *"Cobertura lógica:  65.0% (13/20 linhas, 2 arquivos)"* ]]; then
    ok gate_conta_logica_com_barra_invertida
  else
    falha gate_conta_logica_com_barra_invertida "exit $code: $saida"
  fi
}

# ---- api: coverage-measure.sh ----
t_api() {
  local P=com.smartboarding.smartboarding_api
  cat > "$TMP/jacoco.csv" <<CSV
GROUP,PACKAGE,CLASS,INSTRUCTION_MISSED,INSTRUCTION_COVERED,BRANCH_MISSED,BRANCH_COVERED,LINE_MISSED,LINE_COVERED,COMPLEXITY_MISSED,COMPLEXITY_COVERED,METHOD_MISSED,METHOD_COVERED
,$P.application.list,ListUseCaseImpl,0,0,0,0,1,9,0,0,0,0
,$P.application.list,ListUseCaseImpl.Inner,0,0,0,0,0,5,0,0,0,0
,$P.infrastructure.web.list.dto,ListResponse,0,0,0,0,3,0,0,0,0,0
,$P.domain.list.entity,DailyList,0,0,0,0,4,0,0,0,0,0
,$P.infrastructure.config,SecurityConfig,0,0,0,0,5,0,0,0,0,0
,$P,SmartboardingApiApplication,0,0,0,0,2,0,0,0,0,0
,$P.infrastructure.web.list,ListController,0,0,0,0,2,8,0,0,0,0
,$P.applicationx.foo,Bar,0,0,0,0,1,1,0,0,0,0
CSV
  local saida
  saida="$(bash "$RAIZ/smartboarding-api/scripts/coverage-measure.sh" "$TMP/jacoco.csv" 2>&1)"
  if [ "$saida" = "$(printf 'api_regra_negocio=14/15\napi_restante=9/12')" ]; then
    ok api_measure_segue_excludes_do_pom
  else
    falha api_measure_segue_excludes_do_pom "$saida"
  fi
}

# ---- gate: medicao quebrada nao pode passar ----
# O gate faz `source` da lib ao lado dele; uma copia com a lib trocada simula a
# medicao falhando (saida vazia) ou devolvendo lixo.
gate_com_lib() { # $1 = corpo de medir()
  local dir="$TMP/gate-$RANDOM"
  mkdir -p "$dir"
  cp "$APP_SCRIPTS/coverage-gate.sh" "$dir/"
  printf 'PASTAS_LOGICA="/providers/"\nmedir() { %s; }\nmedir_logica() { medir "$1" x; }\n' "$1" > "$dir/coverage-lib.sh"
  MIN_FILES=0 MIN_PCT=0 MIN_LOGIC_PCT=0 bash "$dir/coverage-gate.sh" "$TMP/win.info" 2>&1
}

t_gate_medicao_invalida() {
  local saida code
  saida="$(gate_com_lib 'return 1')"; code=$?
  if [ "$code" -eq 1 ] && [[ "$saida" == *"medição inválida"* ]]; then
    ok gate_reprova_se_medicao_falhar
  else
    falha gate_reprova_se_medicao_falhar "exit $code: $saida"
  fi
  saida="$(gate_com_lib 'echo abc def ghi')"; code=$?
  if [ "$code" -eq 1 ] && [[ "$saida" == *"medição inválida"* ]]; then
    ok gate_reprova_se_medicao_vier_com_lixo
  else
    falha gate_reprova_se_medicao_vier_com_lixo "exit $code: $saida"
  fi
}

t_compare
t_app
t_api
t_gate_medicao_invalida

echo "$passou passaram, $falhou falharam"
[ "$falhou" -eq 0 ]
