# Correções pré-banca: código alinhado à monografia

- **Data:** 2026-11-30
- **Status:** aprovado em 2026-11-30, com os ajustes do autor já incorporados
- **Fonte:** revisão da monografia × código feita pelo autor; decisões tomadas no brainstorming de 2026-11-30.

## 1. Por quê

A banca vai ler a monografia e abrir a `main`. Hoje há pontos onde o texto descreve um
comportamento que o código não tem (ou tem errado). O objetivo é **manter o texto da
monografia como está** e fazer o código ficar verdadeiro em relação a ele, com testes que
provem cada afirmação.

### Objetivos
- A `main` contém o mapa do trajeto (PR #13) e todas as correções abaixo.
- Cada afirmação citada (4.6, 4.7.1, 4.9, 5.1.7, 5.1.9, 5.1.10, 5.2, RF07, RF16, RNF06,
  Tabela 4.13/UC10, seção 2.7) tem código e teste correspondentes.
- Tudo entra por pull request, com CI verde (job `ci`).

### Não-objetivos
- Editar o texto da monografia.
- Fazer o e2e rodar automaticamente (a instabilidade do emulador no runner continua).
- Resolver o check de docstrings do CodeRabbit.
- Endpoint de edição manual de relatório.

### Antiobjetivos (falha mesmo se “funcionar”)
- Expor e-mail ou dado pessoal de colegas ao aluno.
- Qualquer credencial (pepper real, `google-services.json`, `firebase_options.dart`,
  service account) no repositório.
- O pepper de dev/teste conseguir valer em produção.
- Baixar a cobertura, mexer em thresholds/filtros existentes ou estourar o gate de 300 linhas.
- Firebase fora do ar derrubar a API ou o app.

## 2. Abordagens consideradas

| | Como chega na main | Trade-off |
|---|---|---|
| **A (escolhida)** | Merge do #13 primeiro; depois um PR por frente, na ordem abaixo | Main ganha o mapa já; PRs pequenos e defensáveis; o gate de cobertura entra antes e julga os PRs seguintes |
| B | Tudo dentro do #13, um merge só | PR gigante; mapa só chega quando o push (que depende do Console) ficar pronto |
| C | Um PR grande depois do #13 | Perde o gate de cobertura julgando cada mudança |

Escolha do autor: **A**.

## 3. Sequência de entrega

| # | Entrega | Branch (proposta) |
|---|---|---|
| 0 | Fechar e mergear o PR #13 | `feature/mapa-do-trajeto-e-ajustes-de-lista` |
| 1 | Gate “cobertura não pode diminuir” no CI | `feature/cobertura-nao-diminui` |
| 2 | Lista e relatório: veículos por direção, reabertura, regeração do relatório | `bugfix/lista-reaberta-e-relatorio-por-direcao` |
| 3 | Relatórios do aluno (RF16) | `feature/relatorios-do-aluno` |
| 4 | Contagem de inscritos em tempo real (RF07) | `feature/lista-em-tempo-real` |
| 5 | e2e com pepper fixo de dev/teste | `fix/e2e-pepper-de-dev` |
| 5b | Rodar o e2e manualmente num emulador local e registrar que passou | — |
| 6 | Push de verdade (FCM) | `feature/push-fcm` |
| 7 | Conferir o CI da `main` depois do último merge | — |

Cada PR: base `main` (depois do #0), template do repo preenchido, CI `ci` verde, sem arquivo de
produção acima de 300 linhas no diff, cobertura não menor que a da `main`. Nenhum commit/push/merge
sem o autor pedir.

## 4. Desenho por entrega

### 4.0 PR #13 (antes do merge)
- **CI:** o job `ci` do #13 está verde (API + App, run 38662853043). O e2e é manual e fica fora.
- **Nitpick CodeRabbit em `smartboarding_app/test/widget/student_home_header_test.dart` (81–119):**
  os testes do avatar e do banner passam a executar `tester.tap` + `pumpAndSettle` e confirmar a
  tela de destino (`ProfileScreen` / `MyRouteScreen`), com os providers que a tela de destino
  exige. O teste “lista fechada continua acessível pelo banner” passa a usar `enrolled: false` e
  verifica o estado “Lista fechada”.
- **Comentário do `PASSWORD_PEPPER` (`.github/workflows/e2e.yml:44`):** resposta no thread
  apontando para a entrega 5 (opção a). O thread não é resolvido por código neste PR.
- **Thread do `date_format_test.dart`:** já resolvido/outdated (commit 3fee358). Nada a fazer.
- **Working tree local:** descartar `.idea/caches/deviceStreaming.xml`. O `pubspec.lock` local só
  tem **downgrades transitivos** (`hooks` 2.1.0→2.0.2, `matcher` 0.12.20→0.12.19, `meta`
  1.19.0→1.18.0, `record_use` 1.1.0→0.6.0, `test_api`…): é efeito de um Flutter SDK local mais
  antigo que o do CI. **Decisão do autor:** descartar e manter o lock versionado (o autor vai
  atualizar o Flutter local para o stable).

### 4.1 Gate “cobertura não pode diminuir” (monografia 4.9 e 5.2)
- **Escopo:** API (JaCoCo) e app (lcov do Flutter).
- **Métrica:** cobertura de **linhas**.
  - API: as duas medições que já existem — regra de negócio (`application.*`) e o restante —
    com os mesmos excludes do `jacoco:check`.
  - App: global e lógica, exatamente como o `scripts/coverage-gate.sh` já mede.
- **“Versão anterior”:** em `pull_request`, o head da `main`; em `push` na `main`, o commit anterior
  (`github.event.before`).
- **Origem da medição anterior:** cada run do `ci` publica um artifact pequeno (JSON com as
  4 porcentagens + SHA). O job atual baixa o artifact do commit base. **Se não existir**
  (expirado, primeira execução), faz checkout do commit base e roda os testes ali para medir —
  nunca pula a checagem.
- **Regra:** reprova se qualquer uma das medições cair em relação à anterior. Os pisos fixos
  atuais (90/70 na API; os do `coverage-gate.sh`) continuam valendo junto.
- **Resumo da run:** tabela com anterior, atual e diferença para cada medição.
- **Restrição:** não altera testes, filtros nem thresholds existentes. A lógica de comparação
  fica num script próprio (`scripts/coverage-compare.sh`), para não inflar o `ci.yml` e para
  ser testável localmente.
- **Comparação:** pelos valores **exatos** (linhas cobertas / total), sem arredondar — compara
  `c_atual × t_anterior` com `c_anterior × t_atual` em inteiros. Qualquer queda reprova; igual
  passa. A casa decimal aparece só no resumo da run. *(Decisão do autor.)*

### 4.2 Lista e relatório (4.6, 4.7.1, 5.1.7, 5.1.10)

**Veículos por direção.** Novo cálculo único, no domínio (ao lado do `VehicleAllocator`):
`passageirosDimensionantes = max(ROUND_TRIP + TO_CAMPUS, ROUND_TRIP + FROM_CAMPUS)`.
Usado nos **dois** lugares que hoje passam o total:
- `ReportUseCaseImpl` (proposta gravada no relatório);
- `ListResponseAssembler.alocacaoAoVivo` (proposta ao vivo na tela da lista).
O `totalEntries` do relatório continua sendo o total de inscritos (é o que a 5.1.10 mostra).

**Reabertura vale para o aluno.** Em `ListUseCaseImpl.assertAcceptingChanges`: se a lista está
`OPEN` **e** `manualOverride`, a checagem do horário de fechamento é pulada. As checagens de status
e de “lista de hoje” continuam. A lista reaberta fica aberta até o admin fechar ou até a virada do
dia (o scheduler já respeita o `manualOverride`), como diz a 4.7.1.

**Relatório recalculado pelo sistema (um por lista, seção 4.6).**
- Novo caso de uso de “recalcular relatório da lista”, que **atualiza o mesmo registro** em
  `reports` (snapshot, `totalEntries`, veículos propostos, `capacityShortfall`) a partir das
  inscrições ativas. Se ainda não há relatório, cria — mantendo a regra de um por lista.
- **Achado da revisão:** hoje o relatório só é gerado pelo scheduler (`SchedulerUseCaseImpl.close`,
  que só olha listas `OPEN`). Quando o admin **fecha manualmente** (`DailyListAdminUseCaseImpl.setStatus`),
  a lista vira `CLOSED`, o scheduler nunca mais a vê e **nenhum relatório é gerado**. *(Decisão do
  autor, monografia 4.6 e 6.1: todo fechamento — scheduler ou manual — gera ou recalcula o
  relatório.)*
- É chamado:
  (a) quando a lista **fecha** — pelo scheduler ou manualmente pelo admin —, incluindo o
  refechamento **depois de uma reabertura manual**;
  (b) quando o admin **inclui um aluno numa lista já fechada** (`WarningUseCaseImpl.enroll`), para
  que ele apareça marcado “Incluído pelo admin” no relatório (5.1.7, 5.1.10).
- Sem endpoint de edição manual: o relatório só muda por esse recálculo.
- **Testes:** um para cada caso — fechamento manual gera relatório; refechamento pós-reabertura
  atualiza o mesmo registro; inclusão
  pelo admin em lista fechada atualiza e marca `addedByAdmin`; nenhum relatório novo é criado;
  veículos calculados por direção (exemplo 30 só ida + 30 só volta → dimensiona 30); aluno entra
  em lista reaberta após o horário; aluno continua barrado em lista fechada sem reabertura.

### 4.3 Relatórios do aluno (RF16, 5.1.10, Tabela 4.13/UC10)
- **API:** endpoints próprios para o aluno, separados dos do admin (rotas exatas ficam com o
  builder, seguindo o padrão `/api/me/...`). `SecurityConfig` libera esses endpoints para
  `STUDENT`; `/api/reports/**` continua só ADMIN, com histórico completo.
- **Lista:** data, rota e total de inscritos; só relatórios cuja **data da lista** está nos
  últimos 7 dias — `dataDaLista >= hoje − 6` no fuso de Brasília via `clock` (7 datas contando
  hoje) *(decisão do autor)*; só de rotas das quais o aluno é membro **hoje**
  (`route_members`) *(decisão do builder)*.
- **Detalhe:** totais por direção (ida e volta, só ida, só volta), passageiros com **nome,
  direção e “Incluído pelo admin”**, e veículos propostos. Relatório fora da janela ou de rota que
  não é dele → 404 (não revela existência).
- **DTO próprio do aluno**, sem e-mail nem id de usuário nem nenhum outro dado pessoal. O snapshot
  JSON gravado não muda; a projeção é feita no servidor.
- **App:** atalho “Relatórios” na home do aluno, abrindo telas que consomem os endpoints do aluno
  (reaproveitando os widgets de exibição do relatório do admin onde couber, sem esconder campo no
  app). Spec de tela nova em `smartboarding_app/docs/specs/relatorios/` + entrada no `PAGES.md`;
  contrato no `smartboarding-api/docs/spec.md` §6.
- **Testes:** aluno vê o de `hoje − 6` e não vê o de `hoje − 7` ou mais antigo; não vê relatório de rota que não é dele; a
  resposta não contém e-mail; admin continua vendo tudo.

### 4.4 Inscritos em tempo real (RF07)
Polling na tela da lista diária com o mesmo intervalo do trajeto (20 s), seguindo o padrão
silencioso de recarga já adotado (sem spinner, sem perder scroll), cancelado no `dispose`.
Teste de widget com relógio falso confirmando que a contagem muda sem reabrir a tela.

### 4.5 e2e com pepper fixo de dev/teste (5.2)
- Um pepper fixo, **público e documentado**, exclusivo para dev/teste. *(Decisão do builder:
  reaproveitar o valor que o `pom.xml` já fixa para os testes unitários, para existir um único
  pepper público em vez de dois.)* O `e2e.yml` passa a usá-lo em vez de `openssl rand`.
- Os hashes do seed (`db/seed/V2__seed_data.sql`) são regerados com esse pepper, lendo o valor de
  forma que o Surefire não interfira (lição já registrada: o pepper dos testes unitários é
  sobrescrito no `pom.xml`).
- **Trava (lista de permissão, decisão do autor):** o pepper de dev/teste só é aceito quando há
  um perfil `local`, `dev` ou `test` ativo. Com qualquer outro perfil, ou com nenhum, a API
  **recusa subir** (fail fast no boot, mesma convenção do mínimo de 32 bytes). Motivo: o perfil
  padrão do `application.properties` é `local`, então travar só no `prod` não protegeria um
  deploy que esqueça o `SPRING_PROFILES_ACTIVE`. Testes cobrindo os dois lados (aceita com
  `local`/`dev`/`test`; recusa com `prod`, outro perfil e nenhum).
- O `.env` local do autor passa a usar o pepper de dev **ou** o autor regera seus hashes; o
  README/`.env.example` explica.
- O comentário de topo do `e2e.yml` é atualizado: o login do seed passa a funcionar; o único
  impedimento para rodar automático continua sendo o emulador.

### 4.6 Push de verdade (2.7, 5.1.9, RNF06)
**Console (o autor faz, com passo a passo):** adicionar o Firebase ao **projeto Google Cloud
existente do login com Google**, registrar o app Android, baixar `google-services.json`, ativar a
Cloud Messaging API, gerar a chave da service account para a API.

**App:**
- Dependências `firebase_core`, `firebase_messaging`, `flutter_local_notifications`.
- **Sem `firebase_options.dart` no repo:** inicialização nativa pelo `google-services.json`. O
  plugin `com.google.gms.google-services` só é aplicado **se o arquivo existir**, para o
  `flutter build apk` funcionar sem ele *(decisão do autor)*. `google-services.json`, `GoogleService-Info.plist` e `firebase_options.dart`
  no `.gitignore`. O app compila, roda e passa no CI sem eles.
- `Firebase.initializeApp()` em `try/catch`: se falhar, o app segue sem push e o mural continua
  funcionando.
- Recebe com o app **fechado, em segundo plano e em primeiro plano**; em primeiro plano, exibe
  via `flutter_local_notifications`.
- Permissão `POST_NOTIFICATIONS` do Android 13+.
- Token: registrado depois de **qualquer** login (senha e Google), atualizado no `onTokenRefresh`,
  **removido no logout** (no servidor, antes de limpar a sessão), para o próximo usuário do mesmo
  aparelho não receber avisos da conta anterior.
- Código multiplataforma; validação real no Android.

**API:**
- Firebase falhando ao iniciar não derruba nada (já é assim; testado). Notificações continuam
  gravadas e aparecendo no mural.
- Garantir que existe endpoint de **remoção** de token do aparelho (criar se faltar).
- **Auditoria de eventos:** confirmar (e corrigir onde faltar) que todos disparam push — abertura
  e fechamento da lista (inclusive manual), início/checkpoints/fim do trajeto, mudança de regras
  da rota, avisos manuais, avisos automáticos agendados e advertência.

**Testes:** registro e remoção do token (incluindo no logout e no refresh), comportamento sem
Firebase no app e na API, e um teste por evento da auditoria que hoje não tenha.

**Docs:** `smartboarding_app/docs/firebase-setup.md` reescrito: status ativado, passo a passo do
Console no projeto existente, onde colocar cada arquivo localmente, o que nunca commitar.

## 5. O que fica com o builder
- Nomes de classes, métodos, rotas exatas dos endpoints do aluno e organização de arquivos,
  seguindo a arquitetura hexagonal e os padrões existentes.
- Como quebrar arquivos para respeitar as 300 linhas.
- Formato do artifact de cobertura.

## 6. Riscos conhecidos
- **Gate de cobertura vs. PRs seguintes:** como o gate entra primeiro, qualquer PR que adicione
  código sem teste proporcional reprova. É o comportamento desejado, mas pode exigir teste extra
  em telas (o lcov do Flutter cai quando teste de tela puxa imports — ver comentário do
  `coverage-gate.sh`).
- **Fallback do gate roda os testes duas vezes** quando o artifact base não existe: a run fica
  mais lenta nesses casos.
- **Push depende do Console:** o código pode ser mergeado antes; o teste real no Android só depois
  que o autor criar os arquivos.
- **Main local desatualizada** (local no #9, `origin/main` no #12): sincronizar antes de abrir
  as branches.
