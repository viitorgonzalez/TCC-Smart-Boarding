#!/usr/bin/env bash
# Compara a cobertura atual com a da versao anterior e reprova qualquer queda.
#
#   scripts/coverage-compare.sh ANTERIOR ATUAL
#
# Cada arquivo tem uma medicao por linha, no formato `nome=cobertas/total`.
# A comparacao e exata, em inteiros (c_atual * t_anterior < c_anterior * t_atual
# e queda); arredondar antes deixaria passar uma queda menor que a casa decimal.
# A porcentagem com uma casa serve so para a tabela do resumo.
#
# Saida: tabela markdown no stdout.
# Exit:  0 nada caiu · 1 alguma medicao caiu · 2 arquivo invalido.
set -euo pipefail
export LC_ALL=C

if [ $# -ne 2 ]; then
  echo "uso: $0 ANTERIOR ATUAL" >&2
  exit 2
fi

declare -A ant_c ant_t visto

# ler ARQUIVO -> ecoa "nome cobertas total" por linha, na ordem do arquivo.
ler() {
  local arquivo="$1" linha nome c t
  if [ ! -f "$arquivo" ]; then
    echo "coverage-compare: $arquivo não encontrado" >&2
    return 2
  fi
  while IFS= read -r linha || [ -n "$linha" ]; do
    linha="${linha%$'\r'}"
    [ -z "$linha" ] && continue
    if [[ ! "$linha" =~ ^([a-z0-9_]+)=([0-9]+)/([0-9]+)$ ]]; then
      echo "coverage-compare: linha inválida em $arquivo: '$linha'" >&2
      return 2
    fi
    echo "${BASH_REMATCH[1]} ${BASH_REMATCH[2]} ${BASH_REMATCH[3]}"
  done < "$arquivo"
}

anterior="$(ler "$1")" || exit 2
atual="$(ler "$2")" || exit 2

while read -r nome c t; do
  [ -z "$nome" ] && continue
  ant_c[$nome]=$c; ant_t[$nome]=$t
done <<<"$anterior"

pct() { awk -v c="$1" -v t="$2" 'BEGIN{ printf "%.1f", (t ? 100*c/t : 0) }'; }

echo "| Medição | Anterior | Atual | Diferença |"
echo "|---|---|---|---|"
caiu=0; invalido=0
while read -r nome c t; do
  [ -z "$nome" ] && continue
  visto[$nome]=1
  if [ -z "${ant_c[$nome]+x}" ]; then
    echo "coverage-compare: '$nome' não existe na medição anterior" >&2
    invalido=1; continue
  fi
  if [ "$t" -eq 0 ]; then
    echo "coverage-compare: '$nome' sem linhas medidas na versão atual" >&2
    invalido=1; continue
  fi
  pc=${ant_c[$nome]}; pt=${ant_t[$nome]}
  p_ant=$(pct "$pc" "$pt"); p_atu=$(pct "$c" "$t")
  dif=$(awk -v a="$p_atu" -v b="$p_ant" 'BEGIN{ printf "%+.1f", a-b }')
  marca=""
  if [ $((c * pt < pc * t)) -eq 1 ]; then
    caiu=1; marca=" ❌"
  fi
  echo "| $nome | ${p_ant}% | ${p_atu}% | ${dif} p.p.${marca} |"
done <<<"$atual"

for nome in "${!ant_c[@]}"; do
  if [ -z "${visto[$nome]+x}" ]; then
    echo "coverage-compare: '$nome' sumiu da medição atual" >&2
    invalido=1
  fi
done

if [ "$invalido" -eq 1 ]; then exit 2; fi
if [ "$caiu" -eq 1 ]; then
  echo
  echo "**A cobertura caiu em relação à versão anterior.**"
  exit 1
fi
exit 0
