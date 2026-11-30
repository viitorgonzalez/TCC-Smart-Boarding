# Entrega 4 — Inscritos em tempo real (RF07): plano de implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A contagem de inscritos (e o que depende dela: divisão por instituição e "Transporte previsto") se atualiza sozinha a cada 20 s nas duas telas de "Lista de hoje", sem reabrir a tela, sem spinner e sem perder o scroll.

**Architecture:** Polling com `Timer.periodic(20 s)` no `State` de cada tela, cancelado no `dispose`, como o `TripFollowScreen`. O tique chama uma recarga **silenciosa**: mantém o dado na tela, troca só quando a resposta chega, e falha de rede não vira erro nem snackbar. Um contador de geração descarta resposta de tique que chegue depois de uma ação do usuário (entrar/sair, fechar/reabrir), para o dado velho não sobrescrever o novo.

**Tech Stack:** Flutter + Provider, `flutter_test` (relógio falso do `tester.pump`), `mocktail`.

**Spec:** `docs/superpowers/specs/2026-11-30-correcoes-pre-banca-design.md` §4.4. Monografia: RF07 ("O sistema deve exibir a quantidade de inscritos na lista em tempo real"), 5.1.3 (Lista de hoje do aluno, Figura 5.3: confirmados por instituição e "Transporte previsto", que "pode mudar conforme os alunos entram e saem") e 5.1.7 (seção "lista de hoje" do detalhe da rota, admin).

## Escopo (decisão do builder, para o autor confirmar na revisão)

- **Aluno — `MyRouteScreen`** (a "Lista de hoje" da 5.1.3, aberta pela rota/banner): faz polling.
- **Admin — `DailyListSection`** (seção "Lista de hoje" do detalhe da rota, 5.1.7): faz polling. Antes, o arquivo (299 linhas) é quebrado em partes, como o autor pediu.
- **Fora:** `AdminListEntriesScreen` (lista nominal de inscritos, 300 linhas; a 5.1.7 a descreve como consulta, não como contagem) e a home do aluno (o banner mostra situação, não a contagem). Se o autor quiser algum dos dois, entra como task a mais.

## Global Constraints

- Intervalo: **20 s**, o mesmo do `TripFollowScreen._intervalo`.
- Recarga silenciosa: sem `AsyncLoading`/`LoadingCard` depois da primeira carga, sem perder o scroll, timer cancelado no `dispose`.
- Falha num tique não mostra erro nem snackbar e mantém o último dado; a carga inicial e as ações do usuário continuam mostrando erro como hoje.
- Nenhum arquivo de produção acima de 300 linhas; cobertura não pode cair.
- Branch `feature/lista-em-tempo-real` a partir da `main` 5bc22f3; PR para `main`.
- Commits convencionais em PT-BR sem acento, com o trailer `Co-Authored-By`; restaurar o `pubspec.lock` antes de cada commit (Flutter local 3.44).

## Review Focus

1. **Resposta de tique chegando depois de uma ação** (aluno entra; tique disparado antes responde depois): a tela voltaria a mostrar "fora da lista" por até 20 s. Coberto por `ticAtrasadoNaoDesfazAEntrada` (Task 1) e `ticAtrasadoNaoDesfazOFechamento` (Task 3).
2. **Sem rede por vários tiques:** um snackbar a cada 20 s ou a tela trocando para erro. Coberto por `falhaNoTicMantemOsDados` (Task 1) e `falhaNoTicNaoMostraSnackbar` (Task 3).
3. **Timer vivo depois de sair da tela** (vazamento e chamadas a widget desmontado). Coberto por `sairDaTelaParaOPolling` (Tasks 2 e 3).
4. **Spinner piscando a cada tique**: coberto pelas asserções `find.byType(CircularProgressIndicator)`/`LoadingCard` = nada durante o tique (Tasks 2 e 3).
5. **Quebrar o `daily_list_section.dart` mudando o que o admin vê:** coberto pelo teste-guarda `secaoMostraContagemEBotoes`, escrito antes da extração (Task 3).

---

### Task 1: Recarga silenciosa no `StudentListProvider`

**Files:**
- Modify: `smartboarding_app/lib/features/lists/providers/student_list_provider.dart`
- Test: `smartboarding_app/test/unit/student_list_provider_refresh_test.dart`

**Interfaces:**
- Produces: `Future<void> StudentListProvider.refresh()` — sem dado ainda: igual a `load()`; com `AsyncData`: busca sem passar por `AsyncLoading`, troca o estado só no sucesso e só se nenhuma `load()`/`enter()`/`leave()` começou depois dele (contador de geração); falha mantém o estado.

- [ ] **Step 1: Testes** (`ListService` do `mocktail`, `Completer` para controlar a ordem):
  - `refreshNaoPassaPorCarregando`: com dado, `refresh()` não notifica `AsyncLoading` (gravar os estados num listener).
  - `refreshTrocaAContagem`: `totalEntries` 3 → 4 depois do `refresh()`.
  - `falhaNoTicMantemOsDados`: `getTodayLists` lança → estado continua o `AsyncData` anterior.
  - `ticAtrasadoNaoDesfazAEntrada`: `refresh()` pendente (Completer A); `enter()` termina com `enrolled: true`; A completa com `enrolled: false` → estado final `isEnrolled == true`.
  - `refreshSemDadoFazLoad`: estado inicial → comporta-se como `load()`.
- [ ] **Step 2:** `flutter test test/unit/student_list_provider_refresh_test.dart` → falha (`refresh` não existe).
- [ ] **Step 3:** Implementar `refresh()` e o contador de geração (incrementado em `load` e `refresh`).
- [ ] **Step 4:** Mesmo comando → PASS. Commit `feat(app): recarga silenciosa da lista do aluno`.

### Task 2: Polling na "Lista de hoje" do aluno (`MyRouteScreen`)

**Files:**
- Modify: `smartboarding_app/lib/features/home/my_route_screen.dart` (vira `StatefulWidget`)
- Test: `smartboarding_app/test/widget/my_route_polling_test.dart`

**Interfaces:**
- Consumes: `StudentListProvider.refresh()` (Task 1).
- Produces: `MyRouteScreen.pollInterval = Duration(seconds: 20)` (constante pública, usada pelos testes).

- [ ] **Step 1: Testes** (fake HTTP como no `student_home_header_test`, relógio falso):
  - `contagemMudaSemReabrirATela`: `/api/lists/today` com `totalEntries: 7`; trocar a resposta para 8; `pump(21 s)` → "8" na tela, sem `CircularProgressIndicator` no meio.
  - `sairDaTelaParaOPolling`: depois de desmontar, `pump(45 s)` não gera nova requisição a `/api/lists/today`.
- [ ] **Step 2:** Rodar → `contagemMudaSemReabrirATela` falha (contagem fica 7).
- [ ] **Step 3:** `Timer.periodic(pollInterval, (_) => context.read<StudentListProvider>().refresh())` no `initState`, `cancel` no `dispose`.
- [ ] **Step 4:** Rodar → PASS. Commit `feat(app): lista de hoje do aluno atualiza sozinha a cada 20s`.

### Task 3: `DailyListSection` em partes e com polling (admin)

**Files:**
- Create: `smartboarding_app/lib/features/lists/widgets/daily_list_card.dart` (o card da lista: data, contagem, status, instituições e botões, hoje o `_listCard`)
- Modify: `smartboarding_app/lib/features/lists/widgets/daily_list_section.dart`
- Test: `smartboarding_app/test/widget/daily_list_section_test.dart`

**Interfaces:**
- Produces: `DailyListCard({required DailyList list, required VoidCallback onToggleStatus, required VoidCallback onDelete, required VoidCallback onEntriesClosed})`; `DailyListSection.pollInterval = Duration(seconds: 20)`.

- [ ] **Step 1: Teste-guarda** (antes de mexer): `secaoMostraContagemEBotoes` — "7 inscritos", "Aberta", "Conduzir trajeto", "Ver inscritos", "Fechar agora". Rodar → PASS no código atual.
- [ ] **Step 2:** Extrair `DailyListCard`; o guarda continua PASS. Commit `refactor(app): card da lista de hoje do admin em arquivo proprio`.
- [ ] **Step 3: Testes do polling:**
  - `contagemMudaSemReabrirATela`: 7 → 8 depois de `pump(21 s)`, sem `LoadingCard`.
  - `falhaNoTicNaoMostraSnackbar`: resposta 500 no tique → card continua com "7 inscritos" e nenhum `SnackBar`.
  - `ticAtrasadoNaoDesfazOFechamento`: com `ListService` do `mocktail` injetável no construtor (`service:` opcional, padrão `ListService()`), o tique pendente responde "Aberta" depois de "Fechar agora" ter recarregado "Fechada" → fica "Fechada".
  - `sairDaTelaParaOPolling`.
- [ ] **Step 4:** Rodar → falham.
- [ ] **Step 5:** Timer no `initState`/`dispose`; `_reload` ganha `{bool silencioso = false}` (no silencioso, falha não mostra snackbar) e o contador de geração.
- [ ] **Step 6:** Rodar → PASS; `wc -l` dos dois arquivos < 300. Commit `feat(app): lista de hoje do admin atualiza sozinha a cada 20s`.

### Task 4: Docs e PR

- [ ] **Step 1:** `smartboarding_app/docs/spec.md` (requisito 2, "Contagem de inscritos em tempo real": como é feito, 20 s, silencioso) e as specs de tela `smartboarding_app/docs/specs/aluno/student-home.md` (que descreve a `MyRouteScreen`) e `smartboarding_app/docs/specs/administrador/route-management.md`. Commit `docs: lista de hoje em tempo real` (junto, este plano).
- [ ] **Step 2:** `flutter analyze && flutter test --coverage && ./scripts/coverage-gate.sh` verdes; push; PR com o template e a tabela de cobertura.
- [ ] **Step 3:** `gh pr checks <n> --watch` → API e App `pass`; no log, `baseline: artifact da run <id da main>` e nenhuma medição caindo.
