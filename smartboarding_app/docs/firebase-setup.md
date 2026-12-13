# Ativação do Firebase / Push (FCM)

Status: **push ativado no código (app e API); depende só da configuração no Console.**

> ℹ️ **Nada aqui é obrigatório para desenvolver.** Sem os arquivos do Firebase, o app compila,
> abre e funciona sem push (o `Firebase.initializeApp` falha e o app usa o `NoopPushService`),
> e a API sobe com um WARN (`Notificações FCM desabilitadas`). Os avisos continuam gravados e
> aparecem no Quadro de avisos de qualquer jeito (RNF06).

## O que o código já faz

| Onde | O quê |
|---|---|
| `lib/core/push/` | `PushService` (interface), `FirebasePushService`, `NoopPushService`, `startPush` (`main.dart`). |
| App aberto | O push chega pelo `onMessage` e vira notificação local (`flutter_local_notifications`), no canal `avisos`. |
| App em segundo plano ou fechado | O próprio Android mostra o push (a API manda payload `notification`), no mesmo canal `avisos`, declarado como padrão no `AndroidManifest.xml`. |
| Permissão | `POST_NOTIFICATIONS` no manifesto; a caixa do Android aparece uma vez, depois do login. |
| Token | Registrado depois de qualquer login (senha, Google, cadastro) e ao abrir o app já logado; registrado de novo quando o FCM troca o token; removido no logout (só o deste aparelho), antes de limpar a sessão. |
| Gradle | O plugin `com.google.gms.google-services` só é aplicado se `android/app/google-services.json` existir. |
| API | Aviso de rota vai para os aparelhos dos **membros da rota** (Tabela 4.12); aviso geral (sem rota, RF14) vai para todos os aparelhos; ação do trajeto vai só para os **inscritos ativos** da lista do dia; mensagens individuais (advertência, "Lista fechada", "Inscrição confirmada") só para a pessoa. Tokens que o FCM declara inválidos são apagados. |

O app usa a configuração nativa lida do `google-services.json` (sem `flutterfire` e sem
`lib/firebase_options.dart`).

## Passo a passo no Console (feito pelo autor)

Use o **mesmo projeto do Google Cloud** em que está o login com Google.

1. Abra o [Firebase Console](https://console.firebase.google.com) e clique em **Adicionar
   projeto** (ou **Criar um projeto**). Na primeira tela, escolha **adicionar o Firebase a um
   projeto do Google Cloud** e selecione o projeto do login com Google. O Google Analytics
   pode ficar **desativado**.
2. Na visão geral do projeto, clique no ícone do **Android** para adicionar um app:
   - **Nome do pacote:** `com.smartboarding.smartboarding_app` (tem que ser exatamente este).
   - **Apelido:** `Smart Boarding` (opcional).
   - **SHA-1:** deixe em branco. O push não precisa, e o login com Google já usa o client
     OAuth que existe no Google Cloud.
3. Baixe o **`google-services.json`** e salve em
   `smartboarding_app/android/app/google-services.json`. Os passos seguintes do assistente
   ("Adicionar o SDK", "Próximas etapas") podem ser pulados, porque o código já está pronto.
4. Em **Configurações do projeto → Cloud Messaging**, confira que a **API Firebase Cloud
   Messaging (V1)** está **Ativada**. Se aparecer "Desativada", use o menu ⋮ ao lado para
   abrir o Google Cloud e ativar.
5. Em **Configurações do projeto → Contas de serviço**, clique em **Gerar nova chave privada**.
   Salve o JSON **fora do repositório** (por exemplo, `C:\Users\<voce>\segredos\firebase-service-account.json`).
6. No `smartboarding-api/.env`, preencha com o caminho absoluto desse arquivo:
   ```
   FIREBASE_CREDENTIALS_PATH=C:/Users/<voce>/segredos/firebase-service-account.json
   ```

## Como conferir

1. Suba a API (`./run-local.sh`). O log deve mostrar **`Firebase inicializado com sucesso.`**
   (e não o WARN de desabilitado).
2. Rode o app num emulador **com Google Play** (o AVD `SmartBoarding_TCC` é) ou num celular:
   `flutter run --dart-define=API_BASE_URL=...`. Faça login. O Android pergunta se o app pode
   enviar notificações; aceite.
3. O log da API deve mostrar `Token FCM registrado para usuário ...`.
4. Mande um aviso pela tela de envio de avisos (Figura 5.9(b)) para a rota do aluno. Ele deve
   chegar com o app aberto, em segundo plano e fechado (seção 2.7).

## Nunca versione

- `smartboarding_app/android/app/google-services.json` e `ios/Runner/GoogleService-Info.plist`
  (cobertos pelo `.gitignore` do app; há um `google-services.json.example` com o formato).
- `lib/firebase_options.dart` (não é usado; também está no `.gitignore` do app).
- A chave da conta de serviço (`.gitignore` da raiz cobre `**/firebase-service-account*.json`).
- O repo tem hook anti-segredo local (`.githooks/pre-commit`) e GitGuardian no CI.

## Contrato com a API

- `POST /api/devices/token { token, platform }`: registra o aparelho. Se o token estava com
  outra conta (mesmo celular), passa para a conta atual.
- `DELETE /api/devices/token { token }`: logout, remove só este aparelho. Sem corpo, remove
  todos os aparelhos da conta (compatibilidade).
