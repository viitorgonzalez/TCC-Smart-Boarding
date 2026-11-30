# Entrega 3 — Relatórios do aluno (RF16): plano de implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** O aluno vê, pelo app, os relatórios dos últimos 7 dias das rotas de que é membro, com totais por direção, passageiros (nome, direção, "Incluído pelo admin") e veículos propostos, sem nenhum dado pessoal além do nome.

**Architecture:** Endpoints próprios em `/api/me/reports` (só `STUDENT`), separados de `/api/reports/**` (só `ADMIN`, sem mudança). Um use case novo filtra por membresia atual e janela `dataDaLista >= hoje − 6` (relógio de Brasília); a projeção do snapshot JSON para um DTO sem e-mail/id é feita no servidor. No app, um card "Relatórios" na home do aluno abre lista e detalhe, reaproveitando as seções de exibição extraídas da tela do admin.

**Tech Stack:** Spring Boot 4 / Java 21 (Spring Data JPA, Testcontainers), Flutter + Provider, `flutter_test`.

**Spec:** `docs/superpowers/specs/2026-11-30-correcoes-pre-banca-design.md` §4.3 (e decisões do autor registradas no §2).

## Global Constraints

- Branch `feature/relatorios-do-aluno` (já criada a partir da `main` 8844471; o 1º commit é o teste do fechamento de sábado pedido pelo autor). PR para `main`; nada direto na `main`.
- Janela: `dailyList.date >= LocalDate.now(clock) − 6` (7 datas contando hoje), com o `Clock` do `SchedulingConfig` (`America/Sao_Paulo`).
- Só rotas das quais o aluno é membro **hoje** (`route_members`).
- DTO do aluno **sem** e-mail, **sem** id de usuário e sem nenhum outro dado pessoal; o snapshot gravado não muda.
- Relatório fora da janela, de rota que não é dele ou inexistente → o mesmo `404` (não revela existência).
- `/api/reports/**` continua `hasRole('ADMIN')`, histórico completo.
- Nenhum arquivo de produção acima de 300 linhas; cobertura não pode cair (gate do CI).
- Commits convencionais em PT-BR sem acento, com o trailer `Co-Authored-By` da sessão.
- O Flutter local é 3.44: restaurar `smartboarding_app/pubspec.lock` antes de cada commit.

## Review Focus

1. **Fronteira da janela no fuso errado:** às 22:00 de Brasília (01:00 UTC do dia seguinte) a janela tem de partir da data de Brasília. Coberto por `janelaUsaADataDeBrasilia` (Task 1).
2. **Aluno sem nenhuma rota:** `IN ()` vazio quebra ou devolve tudo em alguns dialetos. Coberto por `alunoSemRotaNaoConsultaORepositorio` (Task 1).
3. **Snapshot corrompido ou de formato antigo** (sem `addedByAdmin`, `tripType` desconhecido): o detalhe não pode dar 500. Coberto por `snapshotInvalidoViraListaVazia` e `campoFaltandoNaoQuebra` (Task 2).
4. **Vazamento de e-mail pelo JSON bruto:** o DTO não pode carregar `snapshotData` como string. Coberto por `respostaNaoTemEmailNemIdDeUsuario` (Task 2).
5. **Admin chamando `/api/me/reports` ou aluno chamando `/api/reports`:** 403 nos dois. Coberto por `adminNaoUsaRotaDoAluno` e `alunoContinuaSemAcessoAoRelatorioDoAdmin` (Task 2).

---

### Task 1: Use case e consulta dos relatórios do aluno

**Files:**
- Create: `smartboarding-api/src/main/java/com/smartboarding/smartboarding_api/domain/report/port/in/FindStudentReportsUseCase.java`
- Create: `smartboarding-api/src/main/java/com/smartboarding/smartboarding_api/application/report/StudentReportUseCaseImpl.java`
- Modify: `domain/report/port/out/ReportRepositoryPort.java`, `infrastructure/persistence/report/ReportJpaRepository.java`, `infrastructure/persistence/report/ReportRepositoryAdapter.java`
- Test: `src/test/.../application/report/StudentReportUseCaseImplTest.java`, `src/test/.../infrastructure/persistence/report/ReportRepositoryAdapterIT.java` (caso novo)

**Interfaces:**
- Produces:
  - `FindStudentReportsUseCase { List<Report> recentFor(UUID userId); Report recentById(UUID userId, UUID reportId); }`
  - `ReportRepositoryPort.findRecentByRoutes(Collection<UUID> routeIds, LocalDate from) : List<Report>`, ordenado por `dailyList.date` DESC, `dailyList.route.name` ASC.
  - `StudentReportUseCaseImpl.WINDOW_DAYS = 7`.

- [ ] **Step 1: Testes do use case** (Mockito, `Clock.fixed` em `America/Sao_Paulo`):
  - `listaSoDasRotasDoAlunoAPartirDeHojeMenos6`: membro de A e B, hoje 14/10 → `findRecentByRoutes({A,B}, 2026-10-08)`.
  - `janelaUsaADataDeBrasilia`: instante `2026-10-15T01:00Z` (14/10 22:00 BRT) → `from = 2026-10-08`.
  - `alunoSemRotaNaoConsultaORepositorio`: sem membresia → lista vazia e `never().findRecentByRoutes`.
  - `detalheDeRelatorioNaJanelaDaRotaDoAluno`: lista de 08/10, rota A, membro de A → devolve.
  - `detalheDeHojeMenos7Da404`: lista de 07/10 → `NotFoundException`.
  - `detalheDeRotaQueNaoEDoAlunoDa404` e `detalheInexistenteDa404`: mesma exceção e mesma mensagem dos dois.
- [ ] **Step 2:** Rodar `./mvnw -q test -Dtest=StudentReportUseCaseImplTest` → falha de compilação (tipos não existem).
- [ ] **Step 3:** Criar a porta e o use case (`@Transactional(readOnly = true)`, dependências `ReportRepositoryPort`, `RouteMemberRepositoryPort`, `Clock`); na porta de saída, `findRecentByRoutes` implementado no JPA por `@Query` com `join fetch` de `dailyList` e `route` (o DTO lê os dois; evita N+1).
- [ ] **Step 4:** Rodar o mesmo comando → PASS.
- [ ] **Step 5: IT** em `ReportRepositoryAdapterIT`: `consultaDoAlunoRespeitaRotaJanelaEOrdem` — relatórios em A (08/10 e 07/10) e em B (10/10); `findRecentByRoutes({A}, 08/10)` devolve só o de A de 08/10; com `{A,B}` devolve B-10/10 antes de A-08/10.
- [ ] **Step 6:** `./mvnw -B verify` → BUILD SUCCESS. Commit `feat(api): consulta de relatorios do aluno por rota e janela de 7 dias`.

### Task 2: Endpoints `/api/me/reports` e DTO sem dado pessoal

**Files:**
- Create: `infrastructure/web/report/StudentReportController.java`, `infrastructure/web/report/StudentReportAssembler.java`, `infrastructure/web/report/dto/StudentReportSummaryResponse.java`, `infrastructure/web/report/dto/StudentReportDetailResponse.java`
- Modify: `infrastructure/config/SecurityConfig.java`
- Test: `src/test/.../infrastructure/web/report/StudentReportControllerTest.java`, `StudentReportAssemblerTest.java`

**Interfaces:**
- Consumes: `FindStudentReportsUseCase` (Task 1).
- Produces (contrato consumido pela Task 3):
  - `GET /api/me/reports` → `ApiResponse<List<StudentReportSummaryResponse>>`, item `{id, listDate, routeName, totalEntries}`.
  - `GET /api/me/reports/{id}` → `ApiResponse<StudentReportDetailResponse>`: `{id, listDate, routeName, totalEntries, roundTrip, toCampus, fromCampus, passengers: [{fullName, tripType, addedByAdmin}], proposedVehicles: [{label, capacity}], capacityShortfall}`; `404` como na Task 1.
  - Ambos `hasRole('STUDENT')`.

- [ ] **Step 1: Testes do assembler** (`ObjectMapper` real):
  - `contaPorDirecao`: snapshot com 2 `ROUND_TRIP`, 1 `TO_CAMPUS`, 1 `FROM_CAMPUS` → 2/1/1.
  - `marcaIncluidoPeloAdmin`: `"addedByAdmin":"true"` → `true`.
  - `snapshotInvalidoViraListaVazia`: `"{"` → passageiros vazios, totais 0, `totalEntries` do relatório mantido.
  - `campoFaltandoNaoQuebra`: item sem `addedByAdmin` e com `tripType` desconhecido → `addedByAdmin=false`, conta em nenhuma direção.
  - `veiculosPropostosViramLista`: `[{"label":"Van 01","capacity":"15"}]` → `label="Van 01"`, `capacity=15`.
- [ ] **Step 2: Testes do controller** (`@WebMvcTest(StudentReportController.class)`, `@Import(StudentReportAssembler.class)`):
  - `alunoListaSeusRelatorios`: 200, `$.data[0].routeName`.
  - `respostaNaoTemEmailNemIdDeUsuario`: snapshot com `email` e `id` → corpo do detalhe não contém o e-mail nem o id do usuário (`content().string(not(containsString(...)))`).
  - `relatorioForaDoAlcanceDa404`: use case lança `NotFoundException` → 404.
  - `adminNaoUsaRotaDoAluno`: `admin()` em `/api/me/reports` → 403.
  - Em `ReportControllerTest`: `alunoContinuaSemAcessoAoRelatorioDoAdmin`: `student()` em `/api/reports` → 403.
- [ ] **Step 3:** Rodar `./mvnw -q test -Dtest='StudentReport*Test,ReportControllerTest'` → falha de compilação.
- [ ] **Step 4:** Implementar. O usuário vem de `userRepository.findByEmail(auth.getName())`, como no `MembershipController`. No `SecurityConfig`, `"/api/me/reports"` e `"/api/me/reports/**"` com `hasRole("STUDENT")`, antes de qualquer matcher mais amplo.
- [ ] **Step 5:** Rodar o mesmo comando → PASS; `./mvnw -B verify` → BUILD SUCCESS. Commit `feat(api): endpoints de relatorio do aluno sem dado pessoal`.

### Task 3: App — card "Relatórios" na home do aluno, lista e detalhe

**Files:**
- Create: `smartboarding_app/lib/features/reports/models/student_report_model.dart`, `lib/features/reports/screens/student_reports_screen.dart`, `lib/features/reports/screens/student_report_detail_screen.dart`, `lib/features/reports/widgets/report_sections.dart`
- Modify: `lib/features/reports/services/report_service.dart`, `lib/features/reports/screens/report_detail_screen.dart` (passa a usar `report_sections.dart`, sem mudar o que mostra), `lib/features/home/student_home_screen.dart`
- Test: `test/unit/student_report_service_test.dart`, `test/widget/student_reports_test.dart`, e o teste existente do detalhe do admin continua passando

**Interfaces:**
- Consumes: contrato da Task 2.
- Produces:
  - `ReportService.getMyReports() : Future<List<StudentReportSummary>>`, `ReportService.getMyReport(String id) : Future<StudentReportDetail>`.
  - `report_sections.dart`: `ReportInfoRow(label, value)`, `DirectionTotals({roundTrip, toCampus, fromCampus})`, `PassengerTile({fullName, tripType, addedByAdmin, subtitle})` (o admin passa o e-mail como `subtitle`; o aluno não passa), `ProposedVehiclesCard(vehicles, shortfall)`.

- [ ] **Step 1: Testes do serviço** (fake HTTP): `listaUsaOEndpointDoAluno` (`GET /api/me/reports`, modelo preenchido) e `detalheTrazPassageirosEVeiculos`.
- [ ] **Step 2: Testes de widget:**
  - `homeDoAlunoTemCardDeRelatorios`: tocar "Relatórios" abre `StudentReportsScreen`.
  - `listaMostraDataRotaETotal` e `listaVaziaExplicaAJanela` ("Nenhum relatório nos últimos 7 dias").
  - `detalheMostraDirecaoPassageirosEVeiculos`: totais "Ida e volta 2 / Só ida 1 / Só volta 1", "Incluído pelo admin" no passageiro marcado, "Van 01".
  - `detalheNaoMostraEmail`: nenhum texto com `@`.
- [ ] **Step 3:** Rodar `flutter test test/unit/student_report_service_test.dart test/widget/student_reports_test.dart` → falha de compilação.
- [ ] **Step 4:** Implementar; extrair as seções do `report_detail_screen.dart` para `report_sections.dart` e usá-las nas duas telas.
- [ ] **Step 5:** `flutter analyze && flutter test --coverage && ./scripts/coverage-gate.sh` → sem issues, tudo passando, gate ok. Restaurar o `pubspec.lock`. Commit `feat(app): relatorios dos ultimos 7 dias para o aluno`.

### Task 4: Docs e PR

- [ ] **Step 1:** `smartboarding-api/docs/spec.md`: RN17 (aluno via `/api/me/reports`, membro hoje, janela `hoje − 6`, 404 sem revelar), §6 (dois endpoints novos; `GET /api/reports` passa a `ADMIN`, como o código já é). App: spec nova `smartboarding_app/docs/specs/relatorios/student-reports.md` e a linha "Relatórios (aluno)" do `docs/PAGES.md` apontando para ela e para `/api/me/reports`. Commit `docs: relatorios do aluno` (junto, este plano).
- [ ] **Step 2:** `./mvnw -B verify` e a suíte do app verdes; push; PR com o template e a tabela de cobertura.
- [ ] **Step 3:** `gh pr checks <n> --watch` → API e App `pass`; no log, `baseline: artifact da run <id da main>` e nenhuma medição caindo.
