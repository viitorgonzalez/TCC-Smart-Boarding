# Lista reaberta depois do horário aceita entrada também no app: plano de implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** O app decide "aceita entrada / Lista fechada" pelo mesmo critério da API. Uma lista reaberta pelo admin depois do horário, ou criada por ele fora do horário, mostra o botão "Entrar na lista" e não "Lista fechada" até o fim do dia.

**Architecture:** A regra do `ListUseCaseImpl.assertAcceptingChanges` (status `OPEN`, lista de hoje, antes do `closeTime` **ou** `manualOverride`) vai para o domínio, como `DailyList.acceptsChangesAt(LocalDate hoje, LocalTime agora)`, e passa a ser a única fonte. O `assertAcceptingChanges` a usa para decidir e mantém os códigos de erro de hoje. O `ListResponse` ganha o campo calculado `acceptingEntries`, montado pelo `ListResponseAssembler` com o `Clock` da aplicação. No app, `DailyList.acceptsChanges` passa a vir desse campo, em vez de ser recalculado pelo `closeTime`. Todas as telas que mostram "Lista fechada" ou o botão de entrar já leem `acceptsChanges` e seguem juntas: card da lista de hoje, banner da home e contador.

**Tech Stack:** Spring Boot 4 / Java 21 (JUnit 5, Mockito, Testcontainers); Flutter + Provider (`flutter_test`, `relogioDoApp`).

**Origem:** bug encontrado na verificação manual do PR #19. A API aceitava a entrada (`manualOverride`, entrega 2), mas o app mostrava "Lista fechada". Monografia 4.7.1 (reabertura pelo admin) e RF07.

## Decisões (aprovadas pelo autor em 30/11/2026)

1. **Nome do campo: `acceptingEntries`** (booleano, sempre presente na resposta).
2. **Fechamento com a tela aberta.** O campo é uma foto do momento da resposta. Se o horário de fechamento passar com a tela aberta, o contador local continua encerrando a lista na hora, como hoje, sem esperar a próxima recarga. Só não encerra se a lista **já estava** depois do horário quando a resposta chegou, porque isso só acontece com a reabertura ou criação manual (`manualOverride`). Nesse caso ela vale até a virada do dia. Para isso o modelo guarda `fetchedAt` (`relogioDoApp.now()` no `fromJson`).
3. **Contador na lista aberta pelo admin fora do horário** (reaberta **ou** criada depois do horário): no lugar de "Inscrições encerradas · fechava às 16:00", mostra "Aberta pelo admin fora do horário · aceita entradas até o fim do dia" (mesma expressão da monografia 4.7.1). Ajuste do autor: a lista criada depois do horário nunca foi "reaberta".
4. **Resposta sem o campo** (fixture antiga ou API desatualizada): `acceptsChanges` é `false`, ou seja, falha fechada, e não recalcula pelo horário. As fixtures de teste que dependem de lista aberta passam a mandar `acceptingEntries: true`.

## Global Constraints

- Uma regra só: a API decide, e o app não recalcula por `closeTime` para dizer se aceita entrada. A única exceção é o encerramento ao vivo da decisão 2, que nunca reabre o que a API fechou.
- Códigos de erro da API inalterados (`LIST_CLOSED`, `LIST_NOT_TODAY`).
- Nenhum arquivo de produção acima de 300 linhas; cobertura não cai (gates de 90%/70% e catraca do app).
- Branch `fix/lista-reaberta-depois-do-horario` a partir da `main` **depois do merge do #19**; PR para `main`.

## Review Focus

1. **Reaberta depois do horário:** a API aceita e o app mostra o botão. Coberto por `reabertaDepoisDoHorarioAceita` (domínio), `respostaMarcaReabertaComoAceitando` (assembler), `reaberturaDepoisDoHorarioPermiteEntrar` (IT) e `cardMostraEntrarNaListaReabertaDepoisDoHorario` (widget).
2. **Criada pelo admin depois do horário** (`create` com motivo, `manualOverride`): mesmo resultado. Coberto por `criadaForaDoHorarioAceita` (domínio) e pelo IT `listaCriadaDepoisDoHorarioPermiteEntrar`.
3. **Lista de outro dia ou fechada com `manualOverride`:** não aceita. Coberto por `overrideNaoValeEmOutroDia` e `overrideNaoReabreListaFechada` (domínio).
4. **Horário passando com a tela aberta** (lista normal): o botão some e o contador encerra sem recarregar. Coberto por `listaNormalEncerraAoPassarDoHorario` (unit do app, relógio avançado).
5. **Banner da home:** "Você ainda não entrou" (não "Lista fechada") com a lista reaberta. Coberto por `bannerDaHomeComListaReaberta` (widget).

---

### Task 1: Regra no domínio e campo no DTO (API)

**Files:**
- Modify: `smartboarding-api/src/main/java/com/smartboarding/smartboarding_api/domain/list/entity/DailyList.java` (`acceptsChangesAt`)
- Modify: `smartboarding-api/src/main/java/com/smartboarding/smartboarding_api/application/list/ListUseCaseImpl.java` (`assertAcceptingChanges` usa a regra; códigos iguais)
- Modify: `smartboarding-api/src/main/java/com/smartboarding/smartboarding_api/infrastructure/web/list/dto/ListResponse.java` (`boolean acceptingEntries`)
- Modify: `smartboarding-api/src/main/java/com/smartboarding/smartboarding_api/infrastructure/web/list/ListResponseAssembler.java` (recebe `Clock`)
- Test: `.../domain/list/entity/DailyListAcceptsChangesTest.java` (novo), `.../infrastructure/web/list/ListResponseAssemblerTest.java` (novo), `ListUseCaseImplTest` (os casos de `LIST_CLOSED`/`LIST_NOT_TODAY` existentes continuam verdes), `ListControllerTest` (JSON traz `acceptingEntries`)

**Interfaces:**
- Produces: `boolean DailyList.acceptsChangesAt(LocalDate today, LocalTime now)`; JSON `acceptingEntries: boolean` em toda resposta de lista (`/api/lists/today`, `/api/lists?date=`, detalhe).

- [ ] **Step 1: Testes do domínio** (rota com `closeTime` 16:00, hoje = 14/10/2026):
  - `abertaAntesDoHorarioAceita`: OPEN, hoje, 15:59 → true.
  - `abertaDepoisDoHorarioNaoAceita`: OPEN, hoje, 16:00 → false.
  - `reabertaDepoisDoHorarioAceita`: OPEN, hoje, 17:00, `manualOverride` → true.
  - `criadaForaDoHorarioAceita`: igual, montada como o `create` fora do horário a monta.
  - `overrideNaoValeEmOutroDia`: OPEN, ontem, `manualOverride` → false.
  - `overrideNaoReabreListaFechada`: CLOSED, hoje, `manualOverride` → false.
- [ ] **Step 2:** `./mvnw -q test -Dtest=DailyListAcceptsChangesTest` → falha de compilação.
- [ ] **Step 3:** Implementar `acceptsChangesAt`. No `assertAcceptingChanges`, a decisão vem dela; quando recusa, o código continua: não `OPEN` → `LIST_CLOSED`; outro dia → `LIST_NOT_TODAY`; senão → `LIST_CLOSED`.
- [ ] **Step 4: Testes do DTO:** `respostaMarcaReabertaComoAceitando` (assembler com `Clock` fixo às 17:00 e lista `manualOverride` → `acceptingEntries` true), `respostaMarcaVencidaComoFechada` (sem override, 17:00 → false), e no `ListControllerTest` o campo presente no JSON.
- [ ] **Step 5:** Rodar → falham; implementar o campo e o `Clock` no assembler; rodar → PASS, com `ListUseCaseImplTest` verde. Commit `fix(api): lista expoe se aceita entrada, com a regra do dominio`.

### Task 2: IT da reabertura e da criação depois do horário

**Files:**
- Test: `smartboarding-api/src/test/java/com/smartboarding/smartboarding_api/ListReopenAfterHoursIT.java` (novo; Testcontainers, `Clock` fixo às 17:00 de um dia útil por `@TestConfiguration`)

- [ ] **Step 1:**
  - `reaberturaDepoisDoHorarioPermiteEntrar`: lista fechada às 16:00 → admin `PATCH /api/lists/{id}` com `OPEN` e motivo → `GET /api/lists/today` do aluno traz `acceptingEntries: true` → `POST /api/lists/{id}/entries` → 200.
  - `listaCriadaDepoisDoHorarioPermiteEntrar`: admin cria a lista do dia às 17:00 com motivo → o aluno vê `acceptingEntries: true` e entra.
  - `listaVencidaSemReaberturaRecusa`: sem reabrir → `acceptingEntries: false` e `POST` → 400 `LIST_CLOSED`.
- [ ] **Step 2:** `./mvnw verify -Dit.test=ListReopenAfterHoursIT` → PASS. Por ser um teste escrito depois do código, provo com uma mutação: tirar o `|| manualOverride` da regra derruba os dois primeiros casos. Commit `test(api): reabertura e criacao depois do horario permitem entrar`.

### Task 3: App usa o campo da API

**Files:**
- Modify: `smartboarding_app/lib/features/lists/models/daily_list_model.dart` (`acceptingEntries`, `fetchedAt`, `acceptsChanges`, `openedOutsideHours`)
- Modify: `smartboarding_app/lib/features/home/widgets/close_countdown.dart` (texto da lista reaberta; recebe a lista ou o booleano)
- Modify: fixtures de teste que montam lista aberta (`acceptingEntries: true`)
- Test: `smartboarding_app/test/unit/daily_list_accepts_changes_test.dart` (reescrito em cima do campo), `smartboarding_app/test/widget/reopened_list_test.dart` (novo)

**Interfaces:**
- Produces: `bool DailyList.acceptsChanges` = `acceptingEntries` e, se a resposta chegou **antes** do `closeTime`, também ainda antes do `closeTime` agora (decisão 2); `bool DailyList.openedOutsideHours` = `acceptingEntries` com a resposta chegando já depois do `closeTime`.

- [ ] **Step 1: Testes** (relógio de teste fixo às 10:00 de 14/10/2026; avançado com `relogioDoApp` onde preciso):
  - unit `campoDaApiDecide`: `acceptingEntries: false` com `closeTime` 23:59 → false; `true` com `closeTime` 00:00 → true (reaberta).
  - unit `semCampoFalhaFechado`: resposta sem o campo → false.
  - unit `listaNormalEncerraAoPassarDoHorario`: `true`, `closeTime` 10:30, resposta às 10:00; relógio em 10:31 → false.
  - unit `reabertaNaoEncerraPeloHorario`: `true`, `closeTime` 09:00, resposta às 10:00 → true e `openedOutsideHours`.
  - widget `cardMostraEntrarNaListaReabertaDepoisDoHorario`: `MyRouteScreen` com a lista reaberta → "Entrar na lista" e "Aberta pelo admin fora do horário · aceita entradas até o fim do dia"; nada de "Inscrições encerradas".
  - widget `bannerDaHomeComListaReaberta`: home → "Você ainda não entrou", não "Lista fechada".
- [ ] **Step 2:** Rodar → falham.
- [ ] **Step 3:** Implementar; atualizar as fixtures; `flutter analyze` limpo.
- [ ] **Step 4:** `flutter test --coverage && ./scripts/coverage-gate.sh` → verde. Commit `fix(app): lista reaberta pelo admin aceita entrada no app`.

### Task 4: Docs e PR

- [ ] **Step 0:** corrigir o comentário do upload do lcov no `.github/workflows/ci.yml`: o lcov de uma tentativa anterior só se mantém quando a re-execução é só do job que falhou (re-executar o run inteiro substitui os artifacts). Pedido do autor.
- [ ] **Step 1:** `smartboarding-api/docs/spec.md`: contrato do `ListResponse` (§6) com `acceptingEntries` e a regra, numa frase, na RN da inscrição. `smartboarding_app/docs/spec.md` e `docs/specs/aluno/student-home.md`: o app não recalcula pelo horário; o caso da lista reaberta. Commit `docs: lista reaberta depois do horario` (junto, este plano).
- [ ] **Step 2:** `./mvnw verify` e `flutter analyze && flutter test --coverage && ./scripts/coverage-gate.sh`; push; PR com o template e a tabela de cobertura; `gh pr checks --watch` com todos verdes.
- [ ] **Step 3:** Verificação manual: depois das 16h, admin reabre a lista no app; o aluno vê "Entrar na lista" e entra. Registrar no PR.
