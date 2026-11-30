# Etapa 0 — Fechar e mergear o PR #13: plano de implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Deixar o PR #13 (`feature/mapa-do-trajeto-e-ajustes-de-lista`) pronto e mergeado na `main`, com o nitpick do CodeRabbit resolvido e o comentário do pepper respondido.

**Architecture:** Só teste de widget e interação no GitHub. Nenhum código de produção muda.

**Tech Stack:** Flutter (flutter_test, provider), `gh` CLI.

**Spec:** `docs/superpowers/specs/2026-11-30-correcoes-pre-banca-design.md` §3 (linha 0) e §4.0.

> Este é o primeiro de 8 planos (um por entrega da §3 do design). Os próximos são escritos
> na hora de executar cada etapa, já sobre a `main` atualizada.

## Global Constraints

- Tudo entra por PR; nada direto na `main`. O merge do #13 é pedido explícito do autor.
- O CI que conta é o job `ci` (API + App). O e2e é manual e fica fora.
- Nenhum arquivo de produção acima de 300 linhas no diff; cobertura não pode cair.
- O check de docstrings do CodeRabbit fica como está.
- Commits convencionais, mensagem em PT-BR sem acento, como no histórico do repo
  (ex.: `test(app): ...`), terminando com o trailer `Co-Authored-By` da sessão.

## Review Focus

1. **Tela de destino que precisa de provider que o teste não monta:** abrir `MyRouteScreen` sem o
   `StudentListProvider` repassado deve quebrar o teste, não passar (é exatamente o bug que o
   CodeRabbit quer pegar). Coberto pelas asserções `find.byType` da Task 2.
2. **`pumpAndSettle` que nunca assenta** por timer periódico na tela de destino: o teste não pode
   ficar pendurado. Coberto pela regra de fallback da Task 2, Step 3.
3. **Lista fechada sem inscrição:** o banner mostra "Lista fechada" e continua abrindo a lista.
   Coberto pelo teste reescrito da Task 2.
4. **Merge com CI vermelho ou desatualizado em relação ao último push:** coberto pela checagem da
   Task 3, Step 3 (os checks precisam ser do commit atual).
5. **`main` local parada no PR #9:** branches seguintes sairiam do lugar errado. Coberto pela
   Task 4, Step 2.

---

### Task 1: Limpar a working tree local

**Files:**
- Descartar: `.idea/caches/deviceStreaming.xml`, `smartboarding_app/pubspec.lock`

- [ ] **Step 1: Conferir que só esses dois arquivos estão modificados**

Run: `git status --porcelain`
Expected: exatamente ` M .idea/caches/deviceStreaming.xml` e ` M smartboarding_app/pubspec.lock`
(mais o `??` dos docs de spec/plano desta sessão, que não são descartados).

- [ ] **Step 2: Descartar**

Run: `git restore .idea/caches/deviceStreaming.xml smartboarding_app/pubspec.lock`
Expected: `git status --porcelain` sem linhas ` M`.

### Task 2: Testes do cabeçalho do aluno executam a navegação

**Files:**
- Modify: `smartboarding_app/test/widget/student_home_header_test.dart:14-119`

**Interfaces:**
- Consumes: `StudentHomeScreen` (`lib/features/home/student_home_screen.dart`) — avatar
  `Key('student_open_profile')` abre `ProfileScreen`; banner `Key('student_today_status')` abre
  `MyRouteScreen` repassando o `StudentListProvider`.

- [ ] **Step 1: Parametrizar o helper**

`abrirHome(WidgetTester tester, {bool comLista = true, bool enrolled = true})` — o campo
`'enrolled'` do item de `/api/lists/today` passa a vir do parâmetro.

- [ ] **Step 2: Reescrever os testes de navegação**

```dart
testWidgets('o avatar abre o perfil', (tester) async {
  await abrirHome(tester);
  await tester.tap(find.byKey(const Key('student_open_profile')));
  await assentar(tester);
  expect(find.byType(ProfileScreen), findsOneWidget);
});

testWidgets('com lista do dia, o banner abre a rota', (tester) async {
  await abrirHome(tester);
  await tester.tap(find.byKey(const Key('student_today_status')));
  await assentar(tester);
  expect(find.byType(MyRouteScreen), findsOneWidget);
  expect(tester.takeException(), isNull);
});

testWidgets('lista fechada continua acessível pelo banner', (tester) async {
  await abrirHome(tester, enrolled: false);
  expect(find.text('Lista fechada'), findsOneWidget);
  expect(find.text('Você está na lista'), findsNothing);
  await tester.tap(find.byKey(const Key('student_today_status')));
  await assentar(tester);
  expect(find.byType(MyRouteScreen), findsOneWidget);
});
```

Os testes "o menu não oferece mais 'Meu perfil'" e "sem lista do dia, o banner não leva a lugar
nenhum" ficam como estão. Imports novos: `ProfileScreen`
(`lib/features/profile/screens/profile_screen.dart`) e `MyRouteScreen`
(`lib/features/home/my_route_screen.dart`).

- [ ] **Step 3: Helper `assentar(WidgetTester tester)`**

Usa `tester.pumpAndSettle()`. Se alguma tela de destino tiver timer periódico e o
`pumpAndSettle` estourar o tempo, troca por `pump()` + `pump(const Duration(milliseconds: 500))`
— só nesse helper, nunca alterando código de produção.

- [ ] **Step 4: Rodar o arquivo**

Run (de `smartboarding_app/`): `flutter test test/widget/student_home_header_test.dart`
Expected: `All tests passed!` (5 testes).

- [ ] **Step 5: Provar que o teste pega o bug que o CodeRabbit citou**

Temporariamente, em `student_home_screen.dart`, abrir `MyRouteScreen` sem `keepList: true`.
Run o mesmo comando. Expected: FAIL no teste do banner. **Desfazer** a mudança
(`git diff lib/` vazio) e rodar de novo: PASS.

- [ ] **Step 6: Suíte + análise + gate**

Run (de `smartboarding_app/`): `flutter analyze && flutter test --coverage && ./scripts/coverage-gate.sh`
Expected: `No issues found!`, todos os testes passando, gate verde.

- [ ] **Step 7: Commit**

```bash
git add smartboarding_app/test/widget/student_home_header_test.dart
git commit -m "test(app): cabecalho do aluno toca e confere a tela aberta"
```

### Task 3: Push, resposta ao CodeRabbit e CI

- [ ] **Step 1: Push**

Run: `git push`
Expected: `feature/mapa-do-trajeto-e-ajustes-de-lista -> feature/mapa-do-trajeto-e-ajustes-de-lista`.

- [ ] **Step 2: Responder o thread do pepper (`.github/workflows/e2e.yml:44`, comentário 4277858510)**

```bash
gh api repos/viitorgonzalez/TCC-Smart-Boarding/pulls/13/comments/4277858510/replies \
  -f body="Procede. Vamos seguir a opção (a) descrita no topo do e2e.yml: um pepper fixo, público e documentado só para dev/teste, com os hashes do seed regerados. A API vai recusar subir com esse pepper fora dos perfis local/dev/test. Fica num PR próprio, fora do escopo deste. O e2e continua manual por causa da instabilidade do emulador no runner."
```

Expected: JSON com o `id` da resposta. O thread **não** é resolvido.

- [ ] **Step 3: Esperar o CI do commit novo**

Run: `gh pr checks 13 --watch`
Expected: `API (Java 21 · Spring Boot)` e `App (Flutter)` = `pass`, no SHA do Step 1
(`gh pr view 13 --json headRefOid` bate com `git rev-parse HEAD`). Se falhar: parar e
diagnosticar com superpowers:systematic-debugging; não mergear.

### Task 4: Merge e sincronização

- [ ] **Step 1: Merge do #13 (merge commit, como os PRs anteriores)**

Run: `gh pr merge 13 --merge`
Expected: `Merged pull request #13`.

- [ ] **Step 2: Atualizar a `main` local**

Run: `git switch main && git pull --ff-only`
Expected: `git log --oneline -1` mostra `Merge pull request #13 ...`.

- [ ] **Step 3: CI da `main` depois do merge**

Run: `gh run list --branch main --workflow ci -L 1` (repetir até `completed`)
Expected: `completed  success`.
