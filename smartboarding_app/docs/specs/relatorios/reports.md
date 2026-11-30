# Spec — Relatórios

> Telas: `ReportsListScreen`, `ReportDetailScreen` · Acesso: 🧑‍💼 (completo). O aluno tem telas
> próprias: [`student-reports.md`](./student-reports.md).
> Provider: `ReportProvider` · Base: [`../PAGES.md`](../../PAGES.md), [`../spec.md`](../../spec.md) §3.5.

## Objetivo

Histórico de fechamentos de lista, com o snapshot dos inscritos e o veículo proposto.
`MyAttendanceScreen` ("Minhas idas", aluno) é um registro diferente — log pessoal de
comparecimento (`GET /lists/my-attendance`), não o relatório operacional do admin.

## Dados & contrato

- Lista: `GET /api/reports?page&size` (só `ADMIN`; o backend ordena pela data da lista, mais
  recente primeiro).
- Detalhe: `GET /api/reports/{id}` (só `ADMIN`) — snapshot completo + veículo(s) proposto(s).

## Layout / seções

- Lista: data, rota, total de inscritos por relatório.
- Detalhe (admin): totais de ida/volta, chips por direção e nome/e-mail dos inscritos no
  fechamento, com a marca de "Incluído pelo admin". **Sem** os veículos propostos — a monografia
  (seção 5.1.10) descreve esta tela sem eles; quem os mostra é o detalhe do aluno. As seções vêm de
  `widgets/report_sections.dart`, compartilhado com as telas do aluno.

## Estados

- Lista vazia (rota nova, nenhuma lista fechada).
- Loading, erro de fetch, paginação (admin).

## Regras aplicáveis

`spec.md` §3.5. Backend: RN8, RN16, RN17.
