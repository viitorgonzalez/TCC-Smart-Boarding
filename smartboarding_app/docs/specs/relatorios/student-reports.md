# Spec — Relatórios do aluno

> Telas: `StudentReportsScreen`, `StudentReportDetailScreen` · Acesso: 🎓
> Entrada: card **Relatórios** na home do aluno · Base: [`../../PAGES.md`](../../PAGES.md).
> Requisito: RF16 (monografia, seção 5.1.10). Backend: RN17.

## Objetivo

O aluno confere como ficou a lista dos últimos dias das rotas dele: quantos foram em cada
direção, quem foi e quais veículos o sistema propôs. Não é o histórico completo do admin nem o
log pessoal de "Minhas idas".

## Dados & contrato

- Lista: `GET /api/me/reports` → `[{id, listDate, routeName, totalEntries}]`, mais recente
  primeiro. O backend filtra: só rotas de que o aluno é membro **hoje** e listas com data
  `>= hoje − 6` (7 datas contando hoje, horário de Brasília).
- Detalhe: `GET /api/me/reports/{id}` → `{..., roundTrip, toCampus, fromCampus,
  passengers[{fullName, tripType, addedByAdmin}], proposedVehicles[{label, capacity}],
  capacityShortfall}`. Fora da janela, de outra rota ou inexistente → `404`.
- **Sem dado pessoal:** a resposta não traz e-mail nem id de ninguém. O app não esconde campo
  nenhum: o que não pode aparecer não chega.

## Layout / seções

- Lista: um item por relatório — rota, data e "N inscritos"; tocar abre o detalhe.
- Detalhe: card com data, total, total de ida e total de volta; chips "Ida e volta / Só ida /
  Só volta"; passageiros com nome, direção e o ícone de "Incluído pelo admin"; veículos propostos
  (rótulo e lugares) e o aviso de lugares faltando, se houver.
- Seções compartilhadas com o detalhe do admin em `widgets/report_sections.dart`.

## Estados

- Lista vazia: "Nenhum relatório nos últimos 7 dias".
- Loading; erro com "tentar de novo" (inclui o `404` de relatório fora do alcance).
