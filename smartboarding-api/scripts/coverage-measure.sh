#!/usr/bin/env bash
# Imprime a cobertura de linhas da API no formato do gate de queda
# (scripts/coverage-compare.sh):
#   api_regra_negocio=cobertas/total
#   api_restante=cobertas/total
# Roda DEPOIS de `./mvnw test` (o relatorio do JaCoCo e gerado na fase test).
#
# Os recortes espelham as duas executions de `jacoco:check` do pom.xml:
#   - regra de negocio: includes **/application/**
#   - restante: excludes **/application/**, **/dto/**, **/entity/**,
#     **/infrastructure/config/** e SmartboardingApiApplication.*
# Mudou o pom, muda aqui junto.
set -euo pipefail
export LC_ALL=C

CSV="${1:-target/site/jacoco/jacoco.csv}"
if [ ! -f "$CSV" ]; then
  echo "coverage-measure: $CSV não encontrado (rodou './mvnw test'?)" >&2
  exit 1
fi

# Colunas: $2 PACKAGE, $3 CLASS, $8 LINE_MISSED, $9 LINE_COVERED.
# O pacote vira caminho ("a.b.c" -> "/a/b/c/") para casar segmento inteiro,
# como o glob **/x/** do JaCoCo.
awk -F',' '
  NR == 1 { next }
  {
    caminho = "/" $2 "/"; gsub(/\./, "/", caminho)
    total = $8 + $9
    if (index(caminho, "/application/") > 0) {
      rc += $9; rt += total; next
    }
    if (index(caminho, "/dto/") > 0 || index(caminho, "/entity/") > 0) next
    if (index(caminho, "/infrastructure/config/") > 0) next
    if ($3 == "SmartboardingApiApplication" || index($3, "SmartboardingApiApplication.") == 1) next
    oc += $9; ot += total
  }
  END {
    printf "api_regra_negocio=%d/%d\n", rc, rt
    printf "api_restante=%d/%d\n", oc, ot
  }
' "$CSV"
