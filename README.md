# Smart Boarding

Aplicativo para gestão do embarque no transporte universitário, desenvolvido como Trabalho de
Conclusão de Curso no Centro Universitário de Formiga (UNIFOR-MG), 2026.

O aluno cria a própria conta, entra na rota com o código que o administrador distribui e se
inscreve na **lista diária**, que abre e fecha sozinha nos horários da rota, informando se vai na
ida, na volta ou em ambas. No fechamento, o sistema gera o relatório do dia e propõe os veículos
adequados à quantidade de passageiros. O administrador gerencia rotas, paradas, instituições e
veículos, conduz o trajeto (início, pontos principais e fim) e envia avisos; o aluno acompanha o
trajeto e recebe notificações push.

Há dois papéis: **aluno** (`STUDENT`) e **administrador** (`ADMIN`). As ações de trajeto são do
administrador; não existe papel de motorista separado.

## Arquitetura

Modelo cliente-servidor, com duas aplicações independentes neste repositório (não é monorepo):

| Pasta | O que é | Tecnologia |
|---|---|---|
| [`smartboarding-api/`](smartboarding-api/) | API REST: todas as regras de negócio, agendamento da lista, push | Java 21 · Spring Boot 4 · PostgreSQL 16 · Flyway · arquitetura hexagonal |
| [`smartboarding_app/`](smartboarding_app/) | Aplicativo do aluno e do administrador | Flutter · Dart 3.11 · Provider · Dio |

O aplicativo cuida só da interface e conversa com a API por HTTPS/JSON com JWT. A API concentra
as regras de negócio, é a única que acessa o banco e fala com os serviços externos de notificação
(Firebase Cloud Messaging), e-mail (Resend) e cálculo de rotas (OSRM). O aplicativo acessa direto
apenas o que não envolve dados do sistema: mapas do OpenStreetMap, ViaCEP, OSRM (para desenhar o
caminho da rota pelas ruas) e o login do Google.

Nenhuma falha em serviço externo impede o aluno de terminar o cadastro ou de entrar na lista:
quando o ViaCEP ou o OSRM não responde, o sistema só deixa de preencher a informação
correspondente e segue funcionando. Se o login com Google falhar, o cadastro com e-mail e senha
continua disponível.

## Pré-requisitos

- JDK 21 e Docker (Postgres local e testes de integração com Testcontainers)
- Flutter com Dart `^3.11.4` (o CI usa Flutter 3.47.7)
- Android Studio com um emulador **com Google Play** (para o push) ou um celular Android

## Como rodar

### 1. API

```bash
cd smartboarding-api
cp .env.example .env          # preencha; os comentários explicam cada variável
docker compose up -d          # Postgres em :5433 e pgAdmin em :5050
./run-local.sh                # API em http://localhost:8080
```

Use sempre o `./run-local.sh`: ele exporta o `.env` e ativa os perfis `local,dev`. O
`./mvnw spring-boot:run` direto não lê o `.env` e falha no boot. O Flyway cria o schema e, no
perfil `dev`, carrega os dados de demonstração.

**Contas de demonstração** (só no perfil `dev`, e só com o `PASSWORD_PEPPER` de dev que vem no
`.env.example`; com outro pepper, o login dessas contas falha):

| Papel | E-mail | Senha |
|---|---|---|
| Administrador | `admin@smartboarding.com` | `sb@2026` |
| Aluno | `fernanda@student.com` (e os demais `@student.com`) | `sb@2026` |
| Aluno | `vitor@student.com` | `sb@2026@123` |

Detalhes em [`smartboarding-api/src/main/resources/db/seed/README.md`](smartboarding-api/src/main/resources/db/seed/README.md).

### 2. Aplicativo

O `./run-local.sh` deixa a API em primeiro plano. Abra **outro terminal na raiz do repositório**:

```bash
cd smartboarding_app
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080 \
            --dart-define=GOOGLE_WEB_CLIENT_ID=<id>.apps.googleusercontent.com
```

- No emulador Android, `10.0.2.2` é o `localhost` da máquina (é também o padrão quando
  `API_BASE_URL` não é informado). Num celular, use o IP da máquina na rede local.
- `GOOGLE_WEB_CLIENT_ID` é o client ID **Web** do Google, o mesmo do `GOOGLE_CLIENT_ID` da API.
  Sem ele, o login com Google fica desabilitado e o resto funciona.

### 3. Push (opcional)

Sem configuração, o app e a API funcionam sem push e os avisos continuam no Quadro de avisos.
Para ativar o Firebase Cloud Messaging, siga
[`smartboarding_app/docs/firebase-setup.md`](smartboarding_app/docs/firebase-setup.md).

## Testes e qualidade

```bash
# API (de dentro de smartboarding-api/)
./mvnw test                   # unitários
./mvnw verify                 # unitários + integração (Testcontainers) + gate de cobertura

# App (de dentro de smartboarding_app/)
flutter analyze
flutter test --coverage && ./scripts/coverage-gate.sh
flutter test integration_test/ --dart-define=API_BASE_URL=http://10.0.2.2:8080   # e2e
```

O e2e precisa da API local (perfil `dev`), de um emulador rodando e de uma **lista aberta hoje**
para a rota do aluno. A lista só é criada de segunda a sexta, depois do horário de abertura da
rota; no fim de semana, ou antes da abertura, o teste falha.

O CI (`.github/workflows/ci.yml`) roda em todo PR:

- **API:** testes unitários e de integração; JaCoCo com mínimo de 90% em `application.*` e 70% no
  restante; arquivo `.java` alterado com mais de 300 linhas reprova.
- **App:** formatação, `flutter analyze`, testes e gate de cobertura.
- **Catraca de cobertura:** nos dois projetos, a cobertura medida não pode cair em relação à
  `main`.

O GitGuardian verifica segredos em todo PR.

O e2e no emulador Android (`.github/workflows/e2e.yml`) é disparado manualmente.

## Deploy

Ainda não há ambiente publicado, mas a API está pronta para container:

- [`smartboarding-api/Dockerfile`](smartboarding-api/Dockerfile): build multi-stage, imagem só
  com o JRE e usuário sem privilégio, já com `SPRING_PROFILES_ACTIVE=prod`.
- [`smartboarding-api/.env.prod.example`](smartboarding-api/.env.prod.example): as variáveis de
  produção.
- O perfil `prod` aplica só o schema, sem as contas de demonstração, e a API se recusa a subir
  com o pepper público de dev.

## Documentação

| Onde | O quê |
|---|---|
| [`smartboarding-api/docs/spec.md`](smartboarding-api/docs/spec.md) | Spec do backend: papéis, regras de negócio (RN), entidades e contratos da API |
| [`smartboarding_app/docs/spec.md`](smartboarding_app/docs/spec.md) | Spec do app: arquitetura, estado e regras do ponto de vista da interface |
| [`smartboarding_app/docs/PAGES.md`](smartboarding_app/docs/PAGES.md) | Índice das telas, com uma spec por tela |
| [`smartboarding_app/docs/firebase-setup.md`](smartboarding_app/docs/firebase-setup.md) | Ativação do push |
| [`docs/README.md`](docs/README.md) | Planos e decisões de projeto (registro histórico) |
| [`CLAUDE.md`](CLAUDE.md) | Mapa do repositório e armadilhas conhecidas |

## Licença

[MIT](LICENSE) © 2026 Vítor Silva Pastor Gonzalez
