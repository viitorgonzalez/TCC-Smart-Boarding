# Entrega 2 — Lista reaberta e relatório por direção: plano de implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A proposta de veículos dimensiona pelo maior sentido (ida ou volta); o aluno consegue entrar numa lista reaberta pelo admin depois do horário; o relatório é gerado ou recalculado no mesmo registro a cada fechamento (scheduler ou manual) e quando o admin inclui alguém numa lista fechada; lista criada pelo admin depois do horário vale como abertura fora do horário; relatórios do admin ordenados pela data da lista.

**Architecture:** Quase tudo na API (Spring Boot, hexagonal). Uma regra de domínio nova (`SeatDemand`) calcula quantos lugares a frota precisa; `ReportUseCaseImpl.execute` passa de "gera uma vez" para "gera ou recalcula no mesmo registro"; os pontos que fecham lista ou mexem em lista fechada chamam esse caso de uso. No app, só o botão de criar lista passa a pedir motivo fora do horário.

**Tech Stack:** Java 21, Spring Boot 4, JUnit 5 + Mockito + AssertJ, MockMvc, Testcontainers; Flutter (flutter_test).

**Spec:** `docs/superpowers/specs/2026-11-30-correcoes-pre-banca-design.md` §4.2 (e §3, linha 2). Tasks 4b e 4c foram pedidas pelo autor na aprovação deste plano.

## Global Constraints

- `passageirosDimensionantes = max(ROUND_TRIP + TO_CAMPUS, ROUND_TRIP + FROM_CAMPUS)`. O `totalEntries` do relatório continua sendo o total de inscritos.
- Reabertura: lista `OPEN` com `manualOverride` pula **só** a checagem do horário de fechamento; status e "lista de hoje" continuam valendo.
- Um relatório por lista (seção 4.6): recálculo **atualiza o mesmo registro** em `reports`; nunca cria um segundo.
- Todo fechamento (scheduler ou manual pelo admin) gera ou recalcula o relatório. Inclusão pelo admin numa lista **fechada** recalcula.
- Sem endpoint de edição manual do relatório.
- Lista criada para hoje depois do `closeTime` da rota: motivo obrigatório, `manualOverride`, aviso aos alunos (como a reabertura). Antes do horário: como hoje.
- `GET /api/reports` ordena por data da lista, mais recente primeiro.
- Nenhum arquivo de produção acima de 300 linhas; cobertura não pode cair (gate do #14).
- Rodar `./mvnw` de dentro de `smartboarding-api/`. Commits convencionais sem acento, com trailer `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Branch `bugfix/lista-reaberta-e-relatorio-por-direcao` (já criada da `main` bbc7b18).
- Flutter local (3.44) rebaixa o `pubspec.lock` em qualquer `flutter test`: restaurar o lock antes de cada commit.

## Review Focus

1. **Lista só com "só ida" e "só volta"** (30 + 30): dimensiona 30, não 60 — no relatório **e** na proposta ao vivo da tela da lista. Testes `SeatDemandTest.idaEVoltaSeparadasDimensionamPeloMaiorSentido` e `ListControllerTest.listaAbertaPropoeVeiculoPeloMaiorSentido` (Task 1).
2. **Lista vazia ou com todo mundo "ida e volta"**: 0 → nenhum veículo; 10 ROUND_TRIP → 10. Testes `SeatDemandTest.semInscritosNaoPedeLugar` e `soIdaEVoltaContaUmaVezCada` (Task 1).
3. **Aluno tentando entrar numa lista fechada pelo admin antes do horário** (`CLOSED` + `manualOverride`): continua barrado com `LIST_CLOSED`. Teste `ListUseCaseImplTest.listaFechadaPeloAdminContinuaBarrandoMesmoAntesDoHorario` (Task 2).
4. **Recálculo de relatório já existente**: mesmo `id`, campos substituídos (não somados). Testes `ReportUseCaseImplTest.recalculoAtualizaOMesmoRegistro` e `recalculoNaoSomaComOValorAntigo` (Task 3).
5. **Admin incluindo aluno em lista ainda aberta**: não gera relatório. Teste `WarningUseCaseImplTest.inclusaoEmListaAbertaNaoMexeNoRelatorio` (Task 4).

---

### Task 1: Demanda de lugares por direção

**Files:**
- Create: `smartboarding-api/src/main/java/com/smartboarding/smartboarding_api/domain/vehicle/service/SeatDemand.java`
- Create: `smartboarding-api/src/test/java/com/smartboarding/smartboarding_api/domain/vehicle/service/SeatDemandTest.java`
- Modify: `.../application/report/ReportUseCaseImpl.java:84-85` (passa `SeatDemand.of(entries)` ao `VehicleAllocator`)
- Modify: `.../infrastructure/web/list/ListResponseAssembler.java:140-148` (`alocacaoAoVivo` carrega as inscrições ativas e usa `SeatDemand.of`)
- Test: `.../application/report/ReportUseCaseImplTest.java`, `.../infrastructure/web/list/ListControllerTest.java`

**Interfaces:**
- Produces: `public static int SeatDemand.of(Collection<ListEntry> entries)` — final class, construtor privado, javadoc citando a fórmula.

- [ ] **Step 1: Testes que falham**

`SeatDemandTest`:
```java
semInscritosNaoPedeLugar                      -> of(List.of()) == 0
soIdaEVoltaContaUmaVezCada                    -> 10 ROUND_TRIP == 10
idaEVoltaSeparadasDimensionamPeloMaiorSentido -> 30 TO_CAMPUS + 30 FROM_CAMPUS == 30
somaIdaEVoltaComOSentidoMaisCheio             -> 5 ROUND_TRIP + 3 TO_CAMPUS + 8 FROM_CAMPUS == 13
```
`ReportUseCaseImplTest.propostaDimensionaPeloMaiorSentidoNaoPeloTotal`: frota ônibus 44 + van 15; 30 TO_CAMPUS + 30 FROM_CAMPUS → `proposedVehicles` só com o ônibus de 44, `capacityShortfall == 0`, `totalEntries == 60`.
`ListControllerTest.listaAbertaPropoeVeiculoPeloMaiorSentido`: lista `OPEN`, `findAllByDailyListIdAndIsActiveTrue` com 30 TO_CAMPUS + 30 FROM_CAMPUS, frota 44 + 15 → `$.data.proposedVehicles` com um item `capacity == 44`, `$.data.capacityShortfall == 0`.

- [ ] **Step 2: Ver falhar** — `./mvnw -q test -Dtest='SeatDemandTest,ReportUseCaseImplTest,ListControllerTest'`: `SeatDemand` não compila; com a classe criada devolvendo o total, os testes de proposta falham propondo ônibus + van.
- [ ] **Step 3: Implementar** `SeatDemand.of` e trocar as duas chamadas do `VehicleAllocator`.
- [ ] **Step 4: Ver passar** — mesmo comando.
- [ ] **Step 5: Commit** `fix(api): proposta de veiculos dimensiona pelo maior sentido, nao pelo total`

### Task 2: Lista reaberta aceita o aluno depois do horário

**Files:**
- Modify: `.../application/list/ListUseCaseImpl.java:82-94` (`assertAcceptingChanges`)
- Test: `.../application/list/ListUseCaseImplTest.java`

- [ ] **Step 1: Testes que falham**

```java
listaReabertaPeloAdminAceitaAlunoDepoisDoHorario         // OPEN + manualOverride, relógio depois do closeTime -> addEntry salva
listaReabertaPeloAdminDeixaSairDepoisDoHorario           // idem para removeEntry
listaFechadaPeloAdminContinuaBarrandoMesmoAntesDoHorario // CLOSED + manualOverride, antes do closeTime -> LIST_CLOSED
listaReabertaDeOutroDiaContinuaBarrando                  // OPEN + manualOverride, date = ontem -> LIST_NOT_TODAY
```
(O caso "OPEN sem override depois do horário → LIST_CLOSED" já existe; continua passando.)

- [ ] **Step 2: Ver falhar** — `./mvnw -q test -Dtest=ListUseCaseImplTest`: os dois primeiros com `LIST_CLOSED`.
- [ ] **Step 3: Implementar** — pular a checagem do `closeTime` quando `list.isManualOverride()`.
- [ ] **Step 4: Ver passar.**
- [ ] **Step 5: Commit** `fix(api): aluno entra na lista reaberta pelo admin depois do horario`

### Task 3: Relatório gerado ou recalculado no mesmo registro

**Files:**
- Modify: `.../domain/report/port/in/GenerateReportUseCase.java` (javadoc: gera, ou recalcula o existente, a partir das inscrições ativas)
- Modify: `.../application/report/ReportUseCaseImpl.java` (`execute`; passa a receber `java.time.Clock` — bean em `SchedulingConfig`)
- Test: `.../application/report/ReportUseCaseImplTest.java`

- [ ] **Step 1: Testes que falham**

Substitui `listaJaComRelatorioDevolveOOriginalSemRegravar` (o comportamento antigo deixa de valer, decisão do autor) por:
```java
recalculoAtualizaOMesmoRegistro
  // existente: id X, totalEntries 1, snapshot só com "Ana"; inscritos agora: Ana + Bia (addedByAdmin)
  // -> save chamado 1x com o MESMO objeto (id X), totalEntries 2,
  //    snapshot com Ana e Bia, Bia com addedByAdmin "true"
recalculoNaoSomaComOValorAntigo
  // existente totalEntries 5, shortfall 3; inscritos agora 2, frota cobre -> totalEntries 2, shortfall 0
recalculoAtualizaGeradoEm
  // existente generatedAt ontem -> depois do execute, generatedAt == LocalDateTime.now(clock fixo)
```

- [ ] **Step 2: Ver falhar** — `./mvnw -q test -Dtest=ReportUseCaseImplTest`.
- [ ] **Step 3: Implementar** — `execute` monta snapshot/total/veículos/shortfall e aplica no relatório existente (ou num novo). Extrair a montagem do snapshot e da proposta para métodos privados; arquivo < 300 linhas.
- [ ] **Step 4: Ver passar.**
- [ ] **Step 5: Commit** `fix(api): relatorio e recalculado no mesmo registro a cada fechamento`

### Task 4: Quem dispara o recálculo

**Files:**
- Modify: `.../application/list/DailyListAdminUseCaseImpl.java` (`setStatus`: ao fechar, `generateReportUseCase.execute(saved)`)
- Modify: `.../application/warning/WarningUseCaseImpl.java` (`enroll`: se `list.getStatus() == CLOSED`, `generateReportUseCase.execute(list)` depois do `save`)
- Test: `DailyListAdminUseCaseImplTest`, `WarningUseCaseImplTest`, `SchedulerUseCaseImplTest`

- [ ] **Step 1: Testes que falham**

```java
// DailyListAdminUseCaseImplTest
fechamentoManualGeraORelatorio            // setStatus(CLOSED) -> verify(generateReportUseCase).execute(saved)
reaberturaNaoMexeNoRelatorio              // setStatus(OPEN)   -> never()
falhaAoGerarRelatorioNaoDesfazOFechamento // execute lança -> setStatus devolve a lista CLOSED, aviso publicado
// WarningUseCaseImplTest
inclusaoEmListaFechadaRecalculaORelatorio // lista CLOSED -> execute(list) depois do save da inscrição (InOrder)
inclusaoEmListaAbertaNaoMexeNoRelatorio   // lista OPEN   -> never()
// SchedulerUseCaseImplTest
fechamentoPeloSchedulerDepoisDeReaberturaRecalcula
  // lista OPEN + manualOverride com date = ontem (virada do dia) -> fecha e chama execute(list)
```

- [ ] **Step 2: Ver falhar** — `./mvnw -q test -Dtest='DailyListAdminUseCaseImplTest,WarningUseCaseImplTest,SchedulerUseCaseImplTest'` (o do scheduler pode já passar: fica como guarda do refechamento).
- [ ] **Step 3: Implementar** — injetar `GenerateReportUseCase` nos dois use cases; falha ao gerar relatório não desfaz a operação (mesmo padrão do scheduler: `try/catch` + `log.error`).
- [ ] **Step 4: Ver passar.**
- [ ] **Step 5: Commit** `fix(api): fechamento manual e inclusao em lista fechada recalculam o relatorio`

### Task 4b: Lista criada pelo admin depois do horário = abertura fora do horário (pedido do autor, 4.7.1)

**Files:**
- Modify: `.../domain/list/port/in/ManageDailyListUseCase.java` — `DailyList create(UUID routeId, LocalDate date, String reason)`
- Modify: `.../application/list/DailyListAdminUseCaseImpl.java` (`create`)
- Modify: `.../infrastructure/web/list/dto/CreateListRequest.java` — `record CreateListRequest(@NotNull UUID routeId, @NotNull LocalDate date, String reason)`
- Modify: `.../infrastructure/web/list/ListController.java` (`create` repassa `reason`)
- Modify (app): `smartboarding_app/lib/features/lists/services/list_service.dart` (`createList(String routeId, DateTime date, {String? reason})`), `lib/features/lists/widgets/daily_list_section.dart` (criação passa pela ação nova)
- Create (app): `smartboarding_app/lib/features/lists/widgets/create_list_action.dart` — `Future<String?> pedirMotivoSeForaDoHorario(BuildContext context, String? closeTime)`: devolve `''` quando ainda está no horário (`timeUntilListClose(closeTime) != null`), o motivo digitado quando já passou, `null` se o admin cancelar
- Test: `DailyListAdminUseCaseImplTest`, `ListControllerTest`, `smartboarding_app/test/widget/create_list_action_test.dart`

Regra: `date == hoje(clock)` **e** `!agora.isBefore(route.closeTime)` → motivo obrigatório (`REASON_REQUIRED`, mesma mensagem do `setStatus`), `manualOverride = true`, aviso aos alunos da rota com título **"Lista aberta fora do horário"**, corpo = motivo (trim), duração `NOTICE_DURATION_HOURS`. Qualquer outro caso: como hoje (motivo ignorado, sem aviso, sem override).

- [ ] **Step 1: Testes que falham**

```java
// DailyListAdminUseCaseImplTest (relógio fixo do teste)
criarListaDeHojeDepoisDoHorarioExigeMotivo         // reason null e "  " -> REASON_REQUIRED, nada salvo
criarListaDeHojeDepoisDoHorarioMarcaOverrideEAvisa // reason " Ônibus extra " -> manualOverride, publish("Lista aberta fora do horário", "Ônibus extra", routeId, 24, null)
criarListaDeHojeAntesDoHorarioContinuaComoAntes    // sem reason -> sem override, publish never()
criarListaDeOutroDiaNaoPedeMotivo                  // amanhã -> sem override, sem aviso
// ListControllerTest
criarListaRepassaOMotivo                           // POST {routeId, date, reason} -> create(route, date, "Ônibus extra")
```
App (`create_list_action_test.dart`, relógio fixo das 10:00 de Brasília):
```dart
'no horário, cria sem perguntar motivo'   // closeTime '16:00:00' -> devolve '' sem abrir diálogo
'fora do horário, pede o motivo'          // closeTime '09:00:00' -> abre o diálogo; digitar e confirmar devolve o texto
'fora do horário, cancelar não cria'      // cancelar -> null
```

- [ ] **Step 2: Ver falhar** — `./mvnw -q test -Dtest='DailyListAdminUseCaseImplTest,ListControllerTest'`; `flutter test test/widget/create_list_action_test.dart`.
- [ ] **Step 3: Implementar** API + app (`NoListTodayCard.onCreate` chama a ação; `null` → não cria; vazio → cria sem `reason`).
- [ ] **Step 4: Ver passar**; `flutter analyze` limpo; `wc -l daily_list_section.dart` < 300.
- [ ] **Step 5: Commit** `feat: lista criada depois do horario exige motivo e avisa os alunos`

### Task 4c: Relatórios do admin ordenados pela data da lista (pedido do autor)

**Files:**
- Modify: `.../infrastructure/web/report/ReportController.java` — default `@SortDefault.SortDefaults({@SortDefault(sort = "dailyList.date", direction = DESC), @SortDefault(sort = "dailyList.route.name", direction = ASC)})`, `size = 20` mantido
- Create: `smartboarding-api/src/test/java/com/smartboarding/smartboarding_api/infrastructure/web/report/ReportControllerTest.java`
- Create: `smartboarding-api/src/test/java/com/smartboarding/smartboarding_api/infrastructure/persistence/report/ReportRepositoryAdapterIT.java` (mesmo padrão de `PasswordResetRepositoryAdapterIT`)

- [ ] **Step 1: Testes que falham**

```java
// ReportControllerTest (WebMvc, FindReportUseCase mockado, captor de Pageable)
listagemPadraoOrdenaPelaDataDaListaMaisRecentePrimeiro
  // GET /api/reports como ADMIN -> sort == DESC "dailyList.date", depois ASC "dailyList.route.name"
// ReportRepositoryAdapterIT (Postgres via Testcontainers)
relatorioRecalculadoNaoPulaParaOTopo
  // lista A (ontem) com relatório gerado AGORA; lista B (hoje) com relatório gerado ontem
  // findAll(sort padrão) -> [B, A]
```

- [ ] **Step 2: Ver falhar** — `./mvnw -q test -Dtest=ReportControllerTest`; o IT com `./mvnw -q verify -Dit.test=ReportRepositoryAdapterIT -Dtest=skip -Dsurefire.failIfNoSpecifiedTests=false`.
- [ ] **Step 3: Implementar.**
- [ ] **Step 4: Ver passar.**
- [ ] **Step 5: Commit** `fix(api): relatorios do admin ordenados pela data da lista`

### Task 5: PR

- [ ] **Step 1:** Atualizar `smartboarding-api/docs/spec.md` (relatório recalculado, lista reaberta, criação fora do horário, ordenação dos relatórios) e a spec da tela de lista do admin em `smartboarding_app/docs/specs/` se descrever o botão de criar. Commit `docs: spec descreve relatorio recalculado, lista reaberta e criacao fora do horario` (junto, este plano).
- [ ] **Step 2:** `./mvnw -B verify` e `flutter analyze && flutter test --coverage && ./scripts/coverage-gate.sh` verdes; push; PR com o template preenchido (seção Cobertura com a tabela da run).
- [ ] **Step 3:** `gh pr checks <n> --watch` → API e App `pass`; no log, `baseline: artifact da run <id da main>` e nenhuma medição caindo.
