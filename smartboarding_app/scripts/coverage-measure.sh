#!/usr/bin/env bash
# Imprime a cobertura do app no formato do gate de queda (scripts/coverage-compare.sh):
#   app_global=cobertas/total
#   app_logica=cobertas/total
# Roda DEPOIS de `flutter test --coverage`.
set -euo pipefail
export LC_ALL=C

LCOV="${1:-coverage/lcov.info}"
if [ ! -f "$LCOV" ]; then
  echo "coverage-measure: $LCOV não encontrado (rodou 'flutter test --coverage'?)" >&2
  exit 1
fi

# shellcheck source=coverage-lib.sh
source "$(dirname "$0")/coverage-lib.sh"

read -r gc gt _ <<<"$(medir "$LCOV" "")"
read -r lc lt _ <<<"$(medir_logica "$LCOV")"
echo "app_global=${gc}/${gt}"
echo "app_logica=${lc}/${lt}"
