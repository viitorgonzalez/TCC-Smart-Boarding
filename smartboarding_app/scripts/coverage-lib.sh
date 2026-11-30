#!/usr/bin/env bash
# Medicao de cobertura do app, compartilhada pelo coverage-gate.sh e pelo
# coverage-measure.sh. Use com `source`.
#
# O lcov gerado no Windows grava `SF:lib\core\...`; o filtro casa contra o
# caminho com `\` trocado por `/`, senao a cobertura da logica da 0/0 la.

# Pastas que contam como "logica" (as mesmas desde a criacao do gate).
PASTAS_LOGICA="/providers/ /services/ /models/ /utils/"

# medir LCOV FILTRO -> "cobertas total arquivos" (FILTRO vazio = tudo)
medir() {
  awk -F: -v filtro="$2" '
    /^SF:/ { sf = $0; gsub(/[\\]/, "/", sf); conta = (filtro == "" || index(sf, filtro) > 0) }
    /^LH:/ { if (conta) lh += $2 }
    /^LF:/ { if (conta) { lf += $2; arquivos++ } }
    END { print lh+0, lf+0, arquivos+0 }
  ' "$1"
}

# medir_logica LCOV -> "cobertas total arquivos" somando PASTAS_LOGICA
medir_logica() {
  local c t f lc=0 lt=0 lf=0 pasta
  for pasta in $PASTAS_LOGICA; do
    read -r c t f <<<"$(medir "$1" "$pasta")"
    lc=$((lc + c)); lt=$((lt + t)); lf=$((lf + f))
  done
  echo "$lc $lt $lf"
}
