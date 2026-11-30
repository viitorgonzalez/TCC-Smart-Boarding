#!/usr/bin/env bash
# Obtem a medicao de cobertura da versao anterior para o gate de queda.
#
#   scripts/coverage-baseline.sh JOB BASE_SHA SAIDA      (JOB = api | app)
#
# 1. Procura o artifact `coverage-JOB` da run verde do workflow `ci` no BASE_SHA.
# 2. Se nao houver (primeira run, artifact expirado), roda os testes do
#    BASE_SHA num git worktree e mede com os scripts ATUAIS.
# 3. Se os dois falharem, sai com erro: a checagem nunca e pulada.
#
# Precisa de GH_TOKEN (com actions:read) para o passo 1.
# Dentro de `if` o `set -e` nao vale: cada passo critico tem `|| return 1`.
set -euo pipefail

if [ $# -ne 3 ] || { [ "$1" != api ] && [ "$1" != app ]; }; then
  echo "uso: $0 api|app BASE_SHA SAIDA" >&2
  exit 2
fi
JOB="$1"; BASE="$2"; SAIDA="$3"
RAIZ="$(cd "$(dirname "$0")/.." && pwd)"
TMP_BASE="${RUNNER_TEMP:-$(mktemp -d)}"

do_artifact() {
  local run_id dir
  run_id="$(gh run list --workflow ci.yml --commit "$BASE" --status success \
    --json databaseId --jq '.[0].databaseId' 2>/dev/null || true)"
  [ -n "$run_id" ] && [ "$run_id" != null ] || return 1
  dir="$(mktemp -d)"
  gh run download "$run_id" -n "coverage-$JOB" -D "$dir" >/dev/null 2>&1 || return 1
  [ -s "$dir/coverage-$JOB.txt" ] || return 1
  cp "$dir/coverage-$JOB.txt" "$SAIDA"
  echo "baseline: artifact da run $run_id"
}

do_rodando_testes() {
  local wt="$TMP_BASE/base-$JOB"
  git -C "$RAIZ" worktree remove --force "$wt" >/dev/null 2>&1 || true
  git -C "$RAIZ" worktree add --detach "$wt" "$BASE" >/dev/null || return 1
  if [ "$JOB" = api ]; then
    (cd "$wt/smartboarding-api" && chmod +x ./mvnw && ./mvnw -B --no-transfer-progress -q test) >&2 || return 1
    bash "$RAIZ/smartboarding-api/scripts/coverage-measure.sh" \
      "$wt/smartboarding-api/target/site/jacoco/jacoco.csv" > "$SAIDA" || return 1
  else
    (cd "$wt/smartboarding_app" && flutter pub get >/dev/null && flutter test --coverage >/dev/null) >&2 || return 1
    bash "$RAIZ/smartboarding_app/scripts/coverage-measure.sh" \
      "$wt/smartboarding_app/coverage/lcov.info" > "$SAIDA" || return 1
  fi
  git -C "$RAIZ" worktree remove --force "$wt" >/dev/null 2>&1 || true
  echo "baseline: medido rodando os testes em ${BASE:0:7}"
}

if do_artifact; then exit 0; fi
if do_rodando_testes; then exit 0; fi
echo "baseline: não foi possível medir a cobertura de ${BASE:0:7}" >&2
exit 1
