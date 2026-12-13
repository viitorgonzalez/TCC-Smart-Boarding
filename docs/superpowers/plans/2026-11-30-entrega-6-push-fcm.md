# Entrega 6: push de verdade (FCM): plano de implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** O aluno recebe no celular, com o app aberto, em segundo plano ou fechado, os avisos que a monografia promete (RF13, RF14, seção 2.7, UC09 e UC do trajeto), e só os que são para ele. O app e a API continuam funcionando sem Firebase (RNF06).

**Architecture:**
- **API, destinatários certos.** Hoje todo aviso de rota faz *broadcast* para todos os aparelhos cadastrados (`NotificationUseCaseImpl.publish` → `findAllTokens`). Isso contraria a Tabela 4.12: o aviso "não chega aos alunos das demais rotas". O push passa a ir para os aparelhos dos **membros da rota**. As ações do trajeto vão só para os **inscritos ativos da lista do dia**, como diz o UC do trajeto ("os alunos inscritos recebem uma notificação a cada ação"). O mural continua gravando o aviso para a rota inteira, sem mudança.
- **API, token por aparelho.** Registrar um token que já pertence a outra conta o move para a conta atual (aparelho compartilhado). O logout remove **só o token daquele aparelho**. Tokens que o FCM declara inválidos são apagados.
- **App.** `firebase_core`, `firebase_messaging` e `flutter_local_notifications` ficam atrás de uma interface `PushService`, com uma implementação Firebase e uma que não faz nada (`NoopPushService`, usada quando o Firebase não sobe). O token é registrado depois de qualquer login e também ao abrir o app com a sessão salva; é atualizado no `onTokenRefresh` e removido no logout, no servidor e antes de limpar a sessão. Em primeiro plano, a notificação aparece pelo `flutter_local_notifications`.

**Tech Stack:** Spring Boot 4 / Java 21 (JUnit 5, Mockito, Testcontainers), Firebase Admin SDK (já no `pom.xml`); Flutter + Provider, `firebase_core`, `firebase_messaging`, `flutter_local_notifications`, `mocktail`.

**Spec:** `docs/superpowers/specs/2026-11-30-correcoes-pre-banca-design.md` §4.6. Monografia: 2.7, RF13, RF14, RNF06, Tabela 4.12 (UC09), UC do trajeto e 5.1.9.

## Decisões para o autor confirmar

1. **Destinatários do push.**
   - Avisos de rota (abertura e fechamento da lista, inclusive manuais; lista aberta fora do horário; mudança de horário da rota; avisos manuais e automáticos): aparelhos dos **membros da rota**.
   - Ações do trajeto (início, chegada em cada ponto, ida concluída, fim e fim manual): só os **inscritos ativos da lista do dia**. O aviso continua no mural da rota inteira.
   - Mensagens individuais que já existem (advertência, "Lista fechada" a cada inscrito, inclusão pelo admin) continuam indo só para a pessoa.
2. **Logout remove só este aparelho:** `DELETE /api/devices/token` passa a receber `{token}` e apaga só esse token da conta. Sem corpo, mantém o comportamento de hoje (apaga todos os aparelhos da conta), para não quebrar quem chama sem token.
3. **Aparelho compartilhado:** registrar um token que hoje pertence a outra conta transfere o token para a conta atual. Hoje isso dá erro 500, por causa da `UNIQUE` do token.
4. **Limpeza de token inválido:** quando o FCM responde `UNREGISTERED` ou `INVALID_ARGUMENT` para um token, a API apaga esse token.
5. **Toque na notificação:** só abre o app, sem levar a uma tela específica. Navegação pelo toque fica fora desta entrega.
6. **Figuras da monografia:** nenhuma tela das Figuras 5.1 a 5.10 muda de aparência. O pedido de permissão de notificação é a caixa do próprio Android, que aparece uma vez depois do login. A verificação no emulador inclui prints da home e do mural (Figura 5.9(a)) lado a lado com os originais.

## Global Constraints

- O app compila, roda e passa no CI **sem** `google-services.json`, `GoogleService-Info.plist` e `firebase_options.dart`. Nenhum desses arquivos é versionado (`.gitignore` do app e da raiz). O plugin `com.google.gms.google-services` só é aplicado se o `google-services.json` existir.
- Sem Firebase, a API sobe e os avisos continuam gravados e no mural (RNF06). Isso já acontece e já é testado, e não pode regredir.
- Nenhuma credencial no repositório. O `FIREBASE_CREDENTIALS_PATH` vem só do `.env`.
- Nenhum arquivo de produção acima de 300 linhas. Cobertura não cai (gates de 90%/70% e catraca do app). Os adaptadores novos do Firebase recebem testes com `mocktail`, para não baixar o `app_global`.
- Telas das Figuras 5.1 a 5.10 com aparência igual no caso da figura.
- Branch `feature/push-fcm`, PR para `main`.

## Review Focus

1. **Aviso de uma rota não chega a aluno de outra rota.** Coberto por `avisoDeRotaVaiSoParaMembrosDaRota` (unit) e `pushDeRotaNaoAlcancaOutraRota` (IT).
2. **Ação de trajeto chega só a inscrito.** Coberto por `acaoDoTrajetoVaiSoParaInscritos`.
3. **Mesmo aparelho, duas contas:** a conta B entra depois que a A saiu (ou depois que o logout da A falhou), e a A não recebe mais nada nesse aparelho. Coberto por `tokenDeOutraContaPassaParaAContaAtual` e, no app, `logoutRemoveTokenAntesDeLimparSessao`.
4. **Sem Firebase no app:** `initializeApp` lança erro, o app abre, o login funciona e nada tenta registrar token. Coberto por `semFirebaseUsaNoopESegue`.
5. **Sessão salva:** abrir o app já logado registra o token, sem precisar de novo login. Coberto por `sessaoSalvaRegistraTokenAoAbrir`.

---

### Task 1: API manda o push para quem a monografia diz

**Files:**
- Modify: `smartboarding-api/.../domain/notification/port/out/DeviceTokenRepositoryPort.java` (`findTokensOfRouteMembers(UUID routeId)` e `findTokensOfActiveEntries(UUID dailyListId)`)
- Modify: `smartboarding-api/.../infrastructure/persistence/notification/DeviceTokenJpaRepository.java` e `DeviceTokenRepositoryAdapter.java` (consultas com `JOIN` em `route_members` e em `list_entries` com `is_active`)
- Modify: `smartboarding-api/.../application/notification/NotificationUseCaseImpl.java` (`publish` manda push para os membros da rota; novo `publishForList(title, body, DailyList list, Integer durationHours)`, que grava no mural da rota e manda push para os inscritos)
- Modify: `smartboarding-api/.../domain/notification/port/in/PublishNotificationUseCase.java` (assinatura do `publishForList`)
- Modify: `smartboarding-api/.../application/trip/TripUseCaseImpl.java` (`announce` usa `publishForList`, mantendo o `REQUIRES_NEW` do `publishIndependente`)
- Test: `NotificationUseCaseImplTest` (casos novos), `TripUseCaseImplTest` (ajuste), `PushAudienceIT` (novo, Testcontainers + seed)

**Interfaces:**
- Produces: `List<String> DeviceTokenRepositoryPort.findTokensOfRouteMembers(UUID routeId)`, `List<String> findTokensOfActiveEntries(UUID dailyListId)`, `Notification PublishNotificationUseCase.publishForList(String title, String body, DailyList list, Integer durationHours)` (transação própria, como o `publishIndependente`).

- [ ] **Step 1: Testes.**
  - `avisoDeRotaVaiSoParaMembrosDaRota`: o `publish` com `routeId` chama `fcmPort.sendToTokens` com os tokens de `findTokensOfRouteMembers(routeId)` e nunca chama `findAllTokens`.
  - `acaoDoTrajetoVaiSoParaInscritos`: o `publishForList` grava a notificação com o `routeId` da lista e manda push para os tokens de `findTokensOfActiveEntries(list.id)`.
  - `semAparelhoNaoChamaFcm`: lista de tokens vazia, `sendToTokens` não é chamado e o aviso continua gravado.
  - IT `pushDeRotaNaoAlcancaOutraRota`: no seed, uma segunda rota com um membro e um token. O aviso da rota do seed não inclui esse token, e o aviso do trajeto não inclui o token de um membro que não está inscrito. O `FcmPort` é substituído por um *spy* que guarda os tokens.
- [ ] **Step 2:** `./mvnw -q test -Dtest=NotificationUseCaseImplTest` → falham.
- [ ] **Step 3:** Implementar as consultas, o `publish` e o `publishForList`, e trocar o `announce` do trajeto.
- [ ] **Step 4:** `./mvnw verify` → verde, com o IT. Commit `fix(api): push vai so para a rota do aviso e para os inscritos no trajeto`.

### Task 2: API cuida do token por aparelho

**Files:**
- Modify: `DeviceController.java` (`DELETE /api/devices/token` com `@RequestBody(required = false) DeviceTokenRemoveRequest`)
- Create: `.../web/notification/dto/DeviceTokenRemoveRequest.java` (`record DeviceTokenRemoveRequest(@NotBlank String token)`)
- Modify: `DeviceTokenUseCaseImpl.java` (registro por token; remoção de um token só), `RemoveDeviceTokenUseCase.java` (`execute(UUID userId, String token)`), `DeviceTokenRepositoryPort` / adapter (`findByToken`, `deleteByUserIdAndToken`, `deleteByTokenIn`)
- Modify: `FcmPort.java` (`List<String> sendToTokens(...)` devolve os tokens inválidos), `FcmAdapter.java` (lê `BatchResponse` e devolve os tokens com `MessagingErrorCode.UNREGISTERED` ou `INVALID_ARGUMENT`), `NotificationUseCaseImpl.java` (apaga os inválidos)
- Test: `DeviceTokenUseCaseImplTest`, `DeviceControllerTest`, `NotificationUseCaseImplTest`, `FcmAdapterTest` (novo)

- [ ] **Step 1: Testes.**
  - `tokenDeOutraContaPassaParaAContaAtual`: o token existe com o usuário A, a conta B o registra e ele é salvo com o usuário B, sem criar outro registro.
  - `logoutComTokenRemoveSoEsteAparelho`: `DELETE` com `{token}` chama `deleteByUserIdAndToken`, e os outros tokens da conta ficam.
  - `logoutSemCorpoRemoveTodos`: comportamento de hoje.
  - `tokensInvalidosSaoApagados`: o `sendToTokens` devolve `["t2"]` e o use case chama `deleteByTokenIn(["t2"])`.
  - `FcmAdapterTest.semFirebaseNaoEnviaENaoFalha`: com o `FirebaseApp` vazio, devolve uma lista vazia sem lançar erro. A leitura dos códigos de erro fica num método puro, `invalidTokens(List<String>, BatchResponse)`, testado com um `BatchResponse` simulado pelo Mockito.
- [ ] **Step 2:** Rodar → falham. **Step 3:** Implementar. **Step 4:** `./mvnw verify` → verde. Commit `fix(api): token de push por aparelho, com troca de conta e limpeza de invalidos`.

### Task 3: Auditoria dos eventos que disparam push (API)

**Files:**
- Test: `SchedulerUseCaseImplTest`, `TripUseCaseImplTest`, `ListUseCaseImplTest` (só o que falta)

Tabela de eventos (RF13, RF14). Cada linha precisa de um teste que verifique **título e destinatários**:

| Evento | Onde dispara | Teste hoje |
|---|---|---|
| Lista aberta (varredura) | `SchedulerUseCaseImpl.announceOpen` | sim |
| Lista fechada (varredura): aviso da rota + mensagem a cada inscrito | `announceClose` / `notifyEnrolled` | **não**: `listaFechadaAvisaRotaEInscritos` |
| Abrir ou fechar manualmente | `DailyListAdminUseCaseImpl.setStatus` | sim |
| Lista criada fora do horário | `DailyListAdminUseCaseImpl.create` | sim |
| Mudança de horário da rota | `RouteScheduleUseCaseImpl` | sim |
| Início, chegada no ponto, ida concluída, fim e fim manual do trajeto | `TripUseCaseImpl.announce` | genérico: `cadaAcaoDoTrajetoAvisaOsInscritos` (parametrizado pelas 5 ações, título e `publishForList`) |
| Aviso manual | `NotificationController.broadcast` | sim |
| Aviso automático agendado | `ScheduledNotificationUseCaseImpl` | sim |
| Advertência | `WarningUseCaseImpl` | sim |
| Inclusão pelo admin depois do fechamento | `ListUseCaseImpl` (`sendToUserUseCase`) | **não**: `inclusaoPeloAdminAvisaOAluno` |

- [ ] **Step 1:** Escrever os 3 testes que faltam, já depois da Task 1. Como o código já existe, provo cada um por mutação: comentar o disparo derruba o teste.
- [ ] **Step 2:** `./mvnw verify` → verde. Commit `test(api): cada evento da monografia dispara o push`.

### Task 4: App recebe o push (Firebase opcional)

**Files:**
- Modify: `smartboarding_app/pubspec.yaml` (`firebase_core`, `firebase_messaging`, `flutter_local_notifications`, nas versões estáveis que resolverem com o Flutter 3.47.7 do CI, fixadas no `pubspec.lock`)
- Modify: `smartboarding_app/android/settings.gradle.kts` (declara `com.google.gms.google-services` com `apply false`) e `android/app/build.gradle.kts` (aplica o plugin só se `file("google-services.json").exists()`)
- Modify: `smartboarding_app/android/app/src/main/AndroidManifest.xml` (`POST_NOTIFICATIONS`)
- Modify: `.gitignore` do app (acrescenta `lib/firebase_options.dart`; os outros dois já estão)
- Create: `smartboarding_app/lib/core/push/push_service.dart`:
  - `abstract class PushService { Future<String?> token(); Stream<String> get onTokenRefresh; Future<void> requestPermission(); }`
  - `NoopPushService`.
- Create: `smartboarding_app/lib/core/push/firebase_push_service.dart`:
  - `FirebasePushService(FirebaseMessaging, FlutterLocalNotificationsPlugin)`;
  - `onMessage` exibe a notificação local;
  - `onBackgroundMessage` como função de topo.
- Create: `smartboarding_app/lib/core/push/push_bootstrap.dart`:
  - `Future<PushService> startPush({Future<void> Function()? initializeApp})`;
  - `initializeApp` em `try/catch` → `NoopPushService` se falhar.
- Modify: `smartboarding_app/lib/main.dart` (`WidgetsFlutterBinding.ensureInitialized()`, `startPush()` antes do `runApp`, e o `PushService` no `MultiProvider`)
- Test: `test/unit/push_bootstrap_test.dart`, `test/unit/firebase_push_service_test.dart` (com `mocktail` no `FirebaseMessaging` e no plugin local)

- [ ] **Step 1: Testes.**
  - `semFirebaseUsaNoopESegue`: `initializeApp` lança erro, `startPush` devolve `NoopPushService`, e o `token()` dele é `null`.
  - `comFirebaseUsaFirebasePushService`.
  - `mensagemEmPrimeiroPlanoViraNotificacaoLocal`: um `RemoteMessage` com título e corpo chama `show` com os mesmos textos.
- [ ] **Step 2:** Rodar → falham. **Step 3:** Implementar. Conferir que `flutter build apk --debug` passa **sem** `google-services.json`.
- [ ] **Step 4:** `flutter analyze && flutter test --coverage && ./scripts/coverage-gate.sh` → verde. Commit `feat(app): recebe push pelo Firebase quando configurado`.

### Task 5: App registra, atualiza e remove o token

**Files:**
- Modify: `smartboarding_app/lib/core/providers/auth_provider.dart` (recebe `PushService`, ou `NoopPushService` por padrão; depois de `login`, `signInWithGoogle` e do `init` com sessão salva, chama `_registrarAparelho()`; no `logout`, chama `NotificationService.removeToken(token)` **antes** de limpar a sessão, ignorando falha de rede)
- Modify: `smartboarding_app/lib/features/notifications/services/notification_service.dart` (`removeToken(String? token)` manda `{token}` no `DELETE`)
- Test: `test/unit/auth_provider_push_test.dart`

- [ ] **Step 1: Testes** (fake `PushService` com token `t1`, `installFakeHttp`):
  - `loginRegistraToken`: `POST /api/devices/token` com `{token: t1, platform: android}`.
  - `loginComGoogleRegistraToken`.
  - `sessaoSalvaRegistraTokenAoAbrir`.
  - `refreshDoTokenRegistraONovo`: o stream emite `t2` e o app manda um novo `POST`.
  - `logoutRemoveTokenAntesDeLimparSessao`: o `DELETE` sai com o Bearer da sessão e `{token: t1}`.
  - `falhaAoRegistrarNaoAtrapalhaLogin`: o `POST` responde 500 e o login segue `authenticated`.
  - `semPushNaoChamaApi`: com `NoopPushService`, nenhuma chamada a `/api/devices`.
- [ ] **Step 2:** Rodar → falham. **Step 3:** Implementar. **Step 4:** Suíte e gate verdes. Commit `feat(app): registra o aparelho no login e remove no logout`.

### Task 6: Docs, verificação real e PR

- [ ] **Step 1:** Reescrever `smartboarding_app/docs/firebase-setup.md`:
  - status: ativado no código e dependente do Console;
  - passo a passo do Console **no projeto Google Cloud existente do login com Google**: adicionar o Firebase, registrar o app Android `com.smartboarding.smartboarding_app`, baixar o `google-services.json` para `android/app/`, ativar a Cloud Messaging API e gerar a chave da service account para o `FIREBASE_CREDENTIALS_PATH` do `.env` da API;
  - o que nunca commitar.
  Atualizar também a spec do app (push, token, permissão) e a da API (destinatários por evento, `DELETE` com token, limpeza de inválidos). Commit `docs: push FCM ativado` (junto, este plano).
- [ ] **Step 2:** `./mvnw verify` e `flutter analyze && flutter test --coverage && ./scripts/coverage-gate.sh`; `flutter build apk --debug` **sem** `google-services.json`; push; PR; checks verdes.
- [ ] **Step 3: Verificação real (depende do autor ter feito o Console).** No emulador `SmartBoarding_TCC` (imagem com Play Services), com o `google-services.json` local e a API com `FIREBASE_CREDENTIALS_PATH`:
  - aviso manual com o app em primeiro plano, em segundo plano e fechado;
  - aviso para outra rota não chega;
  - ação do trajeto chega só para quem está inscrito;
  - logout e login com outra conta no mesmo aparelho: a conta anterior não recebe mais.
  Registrar no PR, com prints. Incluir prints da home e do mural (Figura 5.9(a)) lado a lado com os originais.
