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

t_compare

echo "$passou passaram, $falhou falharam"
[ "$falhou" -eq 0 ]
