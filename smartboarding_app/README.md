# smartboarding_app

Aplicativo Flutter do Smart Boarding (aluno e administrador). Ele consome a API em
[`../smartboarding-api`](../smartboarding-api).

Como rodar, testar e configurar está no [README da raiz](../README.md). Aqui ficam só os atalhos:

```bash
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080 \
            --dart-define=GOOGLE_WEB_CLIENT_ID=<id>.apps.googleusercontent.com
flutter test --coverage && ./scripts/coverage-gate.sh
```

| Documento | O quê |
|---|---|
| [`docs/spec.md`](docs/spec.md) | Arquitetura, estado (Provider) e regras do ponto de vista da interface |
| [`docs/PAGES.md`](docs/PAGES.md) | Índice das telas, com uma spec por tela |
| [`docs/firebase-setup.md`](docs/firebase-setup.md) | Ativação do push (FCM) |
| [`docs/design/`](docs/design/) | Design system (tokens) e prompts de layout |
