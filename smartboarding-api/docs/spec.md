# SmartBoarding API — Especificação

> Escopo: backend (`smartboarding-api/`). Descreve o sistema como ele **é** — contrato,
> arquitetura e regras de negócio no estado atual. Histórico de decisões e discussões de
> mudança vivem em `personal-harness/docs/work/`, não aqui.

---

## 1. Visão Geral

### Problema

O controle de embarque no ônibus universitário (Unifor + instituições parceiras) era feito
manualmente por grupo de WhatsApp: alunos escreviam o próprio nome numa lista, o grupo "fechava"
por mensagem humana, o tamanho do veículo era decidido contando nomes, e não havia aviso
automático de saída do ônibus. Sujeito a erro (duplicatas, fechamento atrasado) e não escalável.

### Objetivo do backend

- Persistir e servir listas diárias de embarque com abertura/fechamento automáticos por horário.
- Contar inscritos em tempo real, sem digitação manual.
- Dar ao aluno as rotas de que ele participa, pelo vínculo criado com o código.
- Gerenciar o código de rota que o admin distribui: gerar, revogar, expirar.
- Propor o veículo adequado no fechamento da lista, a partir da capacidade cadastrada.
- Disparar notificações push (FCM) nos momentos certos, e dar ao admin os endpoints de ação
  manual (trajeto, notificação livre).
- Expor um contrato estável o suficiente pro app Flutter consumir sem acoplamento a detalhes de
  persistência.

### Fora de escopo

- Rastreamento em tempo real (GPS) do ônibus — o mapa mostra pontos fixos, não a posição ao vivo.
- Pagamento/cobrança.
- Múltiplas rotas ativas atendendo a mesma instituição simultaneamente — cada instituição
  pertence a uma única rota ativa por vez.

---

## 2. Papéis e Permissões

Fonte de verdade: `SecurityConfig.java` (`infrastructure/config/`).

| Papel | Pode | Não pode |
|---|---|---|
| **Público** (sem token) | Login, consultar rotas, consultar/submeter convite de cadastro, recuperação de senha | Tudo o resto |
| **`STUDENT`** | Criar a própria conta e entrar em rota(s) por código, ver a lista do dia das próprias rotas, entrar/sair da própria inscrição, ver detalhe de rota (com mapa/paradas), registrar/remover o próprio device token, ver notificações (histórico), ver relatórios dos últimos 7 dias | Gerenciar rotas/instituições/veículos, gerar código de rota, aprovar alteração de perfil, enviar notificações, ver relatórios além de 7 dias, ações de trajeto |
| **`ADMIN`** | Tudo: CRUD de rotas/instituições/veículos/paradas, aprovar/negar cadastros pendentes, gerar convite, promover/rebaixar o papel de uma conta existente, listar usuários, ver relatórios completos, enviar notificações (com imagem), ações de trajeto (iniciar/checkpoint/finalizar) | — |

`/api/lists/{id}/entries` (entrar/sair da lista) libera qualquer papel autenticado, não só
`STUDENT` — comportamento intencional (admin também pode embarcar).

⚠️ **`ADMIN` não tem alcance irrestrito sobre rota/instituição.** Escrita em paradas, veículos,
códigos de convite e avisos recorrentes de uma rota passa por `AdminGuard`/`AdminScope`, que exige
que o admin **administre** aquela rota ou instituição (`403 NOT_YOUR_ROUTE` /
`NOT_YOUR_INSTITUTION`). O alcance vem das instituições que ele mesmo declarou no próprio perfil
(`user_institutions` — a mesma tabela do aluno) e das rotas que elas atendem
(`institutions.route_id`), mais toda rota **sem** instituição vinculada ainda, que fica visível a
qualquer admin (senão ninguém conseguiria abrir uma rota recém-criada pra vincular a primeira
instituição). Sem essa checagem, um admin do IFMG conseguia mexer na rota da UNIFOR.

---

## 3. Arquitetura

### 3.1 Estrutura de pacotes (hexagonal / ports & adapters)

```
com.smartboarding.smartboarding_api/
├── domain/<contexto>/            # regra de negócio pura
│   ├── entity/                   # entidades do contexto
│   └── port/
│       ├── in/                   # *UseCase (interface) — o que o domínio oferece
│       └── out/                  # *RepositoryPort/porta de infra (interface)
├── application/<contexto>/       # *UseCaseImpl — implementação dos casos de uso
├── infrastructure/
│   ├── web/<contexto>/           # *Controller + dto/ (Request/Response)
│   │   └── common/               # GlobalExceptionHandler
│   ├── email/                    # ResendEmailAdapter
│   ├── storage/                  # R2StorageAdapter
│   ├── fcm/                      # FcmAdapter
│   └── config/                   # SecurityConfig, FirebaseConfig, ...
└── shared/
    ├── exception/                 # AppException, NotFoundException, ConflictException,
    │                               # UnauthorizedException, BadRequestException
    └── web/                       # ApiResponse<T>
```

Contextos (`<contexto>`): `user`, `route`, `institution`, `vehicle`, `stop`, `list`, `report`,
`notification`, `membership`.

### 3.2 Persistência

- PostgreSQL 16, Flyway. Migrations em `V1__initial_schema.sql` + `V2__seed_data.sql` +
  incrementais a partir de `V3`. Nunca editar uma migration já aplicada — mudança de schema é
  sempre uma migration nova.
- Tabelas: `users`, `routes`, `institutions`, `vehicles`, `stops`, `daily_lists`, `list_entries`
  (com `trip_type`), `reports` (com `proposed_vehicles`), `device_tokens`, `notifications`,
  `route_invite_codes`, `route_members`, `user_institutions`, `password_reset_requests`.
  Todas com PK `UUID`.

### 3.3 Autenticação e sessão

- JWT via `spring-security-oauth2-resource-server`, algoritmo HS256, expiração de 1h, issuer
  `smartboarding-api`. Claim `scope` carrega o papel do usuário, prefixado `ROLE_` na conversão
  pra `hasRole(...)`.
- Senha: Argon2id com um **pepper** por cima (`PepperedPasswordEncoder`), não BCrypt puro. O
  pepper (`app.security.password-pepper`, ≥32 bytes) mora só no `.env`, nunca no banco — banco
  vazado sozinho continua impossível de quebrar sem o pepper, `.env` vazado sozinho não carrega
  senha nenhuma junto. Ele entra via **HMAC-SHA256 antes do Argon2id**, não concatenado na senha
  crua: concatenar deixaria o pepper sujeito ao mesmo ataque de força bruta que ele existe pra
  evitar — o HMAC trata senha e pepper como chaves independentes. Conta criada pelo Google e que
  nunca definiu senha local guarda `password = null`, nunca um placeholder — um hash fixo viraria
  uma senha real e adivinhável.
- **Pepper público de dev/teste.** Para o seed e o e2e funcionarem sem segredo versionado, existe um
  pepper **publicado de propósito**: `unit-teste-pepper-fixo-de-32-caracteres-no-minimo` (o mesmo
  que o `pom.xml` entrega ao Surefire). Os hashes das contas do seed valem com ele desde
  `db/seed/V8__seed_dev_pepper.sql`. A API continua lendo o pepper **só** do `PASSWORD_PEPPER`; a
  constante `DevPasswordPepper.VALUE` existe apenas para a trava abaixo reconhecer o valor e para
  os testes — nunca é valor padrão em nenhum perfil.
  - **Trava:** com esse pepper, a API recusa subir (fail fast no boot, como o mínimo de 32 bytes)
    se algum perfil ativo estiver fora de `local`/`dev`/`test` ou se nenhum estiver ativo —
    `prod,dev` é recusado, basta o `prod` presente.
  - **Limitação conhecida:** o perfil padrão do `application.properties` é
    `${SPRING_PROFILES_ACTIVE:local}`. Um deploy que esqueça a variável sobe com `local` ativo, e
    a trava não o pega. O risco é pequeno porque, para o pepper de dev chegar a produção, três
    coisas teriam que falhar juntas: (1) o `PASSWORD_PEPPER` **não tem valor padrão** — sem ele a
    API não sobe, então alguém teria que configurar o valor de dev à mão; (2) o seed (as contas de
    senha conhecida) só entra pelo perfil `dev`, não pelo `local`, então mesmo nesse caso o banco
    nasce sem contas de demonstração; (3) o `Dockerfile` já define `SPRING_PROFILES_ACTIVE=prod`,
    e com `prod` a trava recusa o boot.
- **Não há refresh token.** Expirou o JWT, entra de novo. O mecanismo de sessão longa
  (`rememberMe` + `POST /api/auth/refresh`) foi desenhado e nunca implementado — não
  existe endpoint, tabela nem coluna.
- Sessão stateless, CSRF desabilitado (API pura, sem cookie).
- Conta apagada ou desativada falha na **autenticação**, não só na autorização: autoridade vazia
  ainda satisfaz `anyRequest().authenticated()`, então um aluno desativado continuaria entrando na
  lista do dia até o token expirar — exatamente o abuso que desativar deveria conter. O
  `JwtAuthenticationConverter` resolve isso lançando antes de qualquer regra de autorização rodar
  (`401` direto do resource server). Banco fora do ar no meio dessa resolução também cai aqui
  (fora do alcance do `@ControllerAdvice`) e responde `503`, nunca deixando indisponibilidade virar
  permissão.

### 3.4 Envelope de resposta

- Sucesso: `{ "data": <payload> }`. Operação sem payload de retorno: `{ "data": { "success": true } }`.
- Erro: `{ "code": "<CODIGO>", "error": "<mensagem>" }`.

### 3.5 Scheduler

- `@EnableScheduling`, em `SchedulerUseCaseImpl` (`application/list/`).
- **Abertura**: às 00:00 (seg-sex), cron único e global — para cada `Route` ativa sem
  `DailyList` do dia, cria uma com `status=OPEN` e grava um aviso para a rota, com push para os
  aparelhos dos membros dela.
- **Fechamento**: por rota, não global — cada rota tem seu próprio `closeTime` (`routes.close_time`,
  default 16:00, editável pelo admin via `PATCH /api/routes/{id}`).
  **Implementado como varredura periódica** (`@Scheduled` a cada 5 min) que fecha toda `DailyList`
  `OPEN` de hoje cujo `closeTime` já passou — não como `TaskScheduler`/`ScheduledFuture` por rota.
  A varredura dá de graça o requisito de recuperar fechamento atrasado após restart, sem precisar
  reconstruir agendamentos, ao custo de fechar com atraso de até 5 min.
- **A inscrição não depende do agendador.** `add`/`remove` validam contra o relógio (data de hoje
  + `closeTime` da rota), não contra a flag `status`. Sem isso, uma janela em que o agendador não
  rodou (API fora do ar no horário, restart, deploy) deixaria a lista `OPEN` e aceitando inscrição
  fora de hora — que foi exatamente o bug observado em 28/08/2026.
- `openTime` é sempre 00:00, fixo — não é um campo editável (só o fechamento varia entre rotas).

---

## 4. Regras de Negócio

### 4.1 Cadastro — autocadastro e código de rota

- **RN13** — Aluno se cadastra sozinho (`POST /api/auth/signup`, só nome, e-mail e senha) e já
  recebe a sessão. A conta nasce **sem rota** e com papel `STUDENT`.
  - **Ninguém cria conta de administrador.** Acesso administrativo é concedido sobre uma conta
    que a própria pessoa criou, por `PATCH /api/users/{id}/role` — ver RN27.
  - `POST /api/auth/google` entra pelo Google; quem entrou assim pode definir uma senha local
    depois (`POST /api/me/password`) e passa a ter os dois caminhos.
- **RN27** — Papel administrativo é **concessão**, não cadastro. Um `ADMIN` promove ou rebaixa
  uma conta existente. Quatro travas: não rebaixa a si mesmo, não rebaixa o último admin, não
  promove conta desativada, e declarar o papel que já vale é no-op (não é erro). Toda mudança
  entra no `user_status_log` com quem concedeu. Remover um admin são duas ações deliberadas:
  rebaixar e depois desativar — e a ordem é **imposta**, não só convenção: `PATCH
  /api/users/{id}/status` recusa desativar uma conta com papel `ADMIN` (`400
  CANNOT_DEACTIVATE_ADMIN`) e recusa desativar a própria conta (`400 CANNOT_DEACTIVATE_SELF`). A
  trava do último admin é protegida por **lock consultivo** do Postgres
  (`pg_advisory_xact_lock`), não `FOR UPDATE`: a trava protege um agregado (quantos admins
  existem), não uma linha específica — sem ele, duas transações rebaixando admins diferentes
  liam a mesma contagem, as duas passavam pela trava, e o sistema ficava sem administrador
  nenhum (recuperação só editando o banco à mão).
  - **A mudança vale na requisição seguinte.** A autoridade de cada requisição é resolvida
    lendo o papel no banco, não a claim `scope` do JWT — ela é carimbada no login e vive 1h.
    Enquanto a claim mandava, o rebaixado seguia admin até o token expirar, e nesse intervalo
    se promovia de volta. Conta desativada ou apagada também perde acesso na hora.
- **RN28** — Primeiro admin de um ambiente novo: quem se cadastrar com o e-mail de
  `BOOTSTRAP_ADMIN_EMAIL` nasce `ADMIN`, **e só enquanto o sistema tiver zero admins**. A
  variável concede o papel a uma conta que a pessoa criou; não cria conta.
  - Vale para os **dois** caminhos que criam conta: `POST /api/auth/signup` e o primeiro
    `POST /api/auth/google`. Valendo só num deles, o operador que escolhesse o outro nasceria
    `STUDENT` e queimaria a janela em silêncio — o caminho restante recusaria por
    `EMAIL_ALREADY_EXISTS` e não sobraria admin pra promovê-lo.
  - A comparação é **exata**, não *case-insensitive*: a unicidade de `email` no Postgres é
    case-sensitive e nada normaliza o valor, então casar sem diferenciar caixa deixaria
    `CHEFE@x` e `chefe@x` serem contas distintas satisfazendo a **mesma** janela.
  - **Risco operacional aceito:** o cadastro não verifica posse de e-mail em lugar nenhum do
    sistema, então `BOOTSTRAP_ADMIN_EMAIL` é, na prática, uma corrida — quem souber a string e
    se cadastrar primeiro vira admin. A unicidade de e-mail garante que só *um* vence, mas não
    garante *quem*. Não é defeito de implementação, é inerente ao desenho aprovado; a mitigação
    é operacional: tratar a variável como segredo de curta duração e completar o cadastro do
    primeiro admin logo após o deploy, não dias depois.
- **RN14** — O acesso à rota vem de um **código** que o `ADMIN` gera
  (`POST /api/routes/{routeId}/invite-codes`) e distribui. O aluno entra com ele
  (`POST /api/me/routes`), e pode pertencer a mais de uma rota.
  - Código tem validade (`ROUTE_INVITE_VALIDITY_DAYS`, default 30 dias) e pode ser revogado.
  - Entrar exige perfil com instituição definida — sem isso a API recusa com
    `PROFILE_INCOMPLETE`.
  - O código só confere a si mesmo; quem decide quem entra é a lista de instituições vinculadas à
    rota (RN15) — `400 INSTITUTION_NOT_SERVED` quando nenhuma instituição do aluno está nessa
    lista, e `400 ROUTE_WITHOUT_INSTITUTION` se a rota ainda não atende nenhuma instituição
    (recusar aqui é mais honesto que deixar entrar e o aluno descobrir depois que não aparece em
    contagem alguma).
  - `Route.admitsNoInstitution` (default `false`) é a exceção deliberada à exigência de perfil
    acima: só quando ligada deixa entrar aluno sem nenhuma instituição declarada. Não afrouxa a
    regra pra quem **tem** instituição — esse continua precisando que a rota atenda a dela.
  - Um código pode travar numa instituição específica (`code.institutionId`); nulo é o código
    **aberto**, que vale pra qualquer instituição que a rota atenda — é o que os códigos emitidos
    antes dessa trava continuam sendo.

### 4.2 Instituições e rotas

- **RN9** — Nome de rota é único entre rotas ativas. Deletar rota é soft-delete
  (`isActive=false`).
- **RN15** — `Institution` (nome, endereço, latitude/longitude) é cadastrada pelo `ADMIN` e
  vinculada a **exatamente uma** rota ativa por vez — vincular a uma instituição já vinculada a
  outra rota ativa retorna conflito. A instituição diz **onde o aluno desce** e em que
  contagem ele entra na lista; ela **não** determina mais a rota dele — isso passou a ser o
  vínculo de `route_members` (RN14). Desativar uma rota desvincula
  automaticamente todas as instituições ligadas a ela, que ficam livres pra serem vinculadas a
  outra rota depois.
- **RN18** — `Route.openTime` e `Route.closeTime` são editáveis pelo `ADMIN`, mas só pelo endpoint
  próprio `PATCH /api/routes/{id}/schedule`, que **exige motivo** e avisa a rota. Uma varredura a
  cada minuto abre e fecha a lista do dia de cada rota nesses horários — segunda a sexta — e cada
  abertura/fechamento automático grava um aviso na caixa da rota. Uma rota tem **no máximo uma
  lista por data** (`409 LIST_ALREADY_EXISTS`).
- **RN24** — Abrir ou fechar a lista fora do horário configurado é permitido ao `ADMIN`, mas exige
  um motivo (`400 REASON_REQUIRED` sem ele). O motivo vira o corpo de uma notificação enviada a
  todos os alunos da rota — não é opcional: quem depende do transporte precisa saber da mudança.
  A decisão manual **vence a varredura** no mesmo dia (`daily_lists.manual_override`): sem isso,
  reabrir depois do `closeTime` durava até o próximo tique. Com o override, o aluno também
  volta a entrar e sair depois do `closeTime` (RN3) — a reabertura vale até a varredura fechar a
  lista do dia. Lista de dia passado fecha mesmo com override — o dia do admin acabou.
  **Criar** a lista de hoje (`POST /api/lists`) depois do `closeTime` da rota é o mesmo caso:
  abertura fora do horário — exige `reason`, marca `manual_override` e avisa a rota ("Lista
  aberta fora do horário"). Antes do horário, ou para outra data, a criação não pede motivo.
- **RN26** — O `ADMIN` pode incluir um aluno na lista **mesmo fechada**
  (`POST /api/lists/{id}/entries/admin`), porque às vezes ele realmente vai embarcar. A inclusão
  pode gerar uma **advertência** ao aluno — colocar o nome no prazo é responsabilidade dele —, mas
  emitir é **escolha do admin** (`issueWarning`): nem todo atraso é falta do aluno (ônibus
  adiantado, problema no app, decisão da coordenação). O aluno vê só as próprias
  (`GET /api/warnings/me`); o admin vê todas e pode remover as aplicadas por engano.
  `list_entries.added_by_admin` marca a origem da inscrição ativa; se o próprio aluno reentra
  depois (mesmo numa entrada que o admin tinha aberto antes), o flag volta a `false` — quem agiu
  agora foi ele, não mais uma inclusão alheia. Incluir alguém numa lista **fechada** recalcula
  o relatório dela (RN8), e o aluno aparece marcado como incluído pelo admin.
- **RN19** — Editar qualquer regra de uma rota (horário de fechamento, instituições vinculadas,
  paradas, veículos) dispara uma notificação automática pros usuários vinculados àquela rota —
  texto gerado pelo sistema, não pelo admin.

### 4.3 Veículos e proposta de frota

- **RN16** — `Vehicle` (tipo, capacidade) é cadastrado pelo `ADMIN`, vinculado a uma rota — uma
  rota pode ter vários veículos disponíveis. No fechamento da lista, o relatório calcula e
  persiste o(s) veículo(s) proposto(s). A demanda é de **assentos no sentido mais cheio**, não o
  total de inscritos: `ROUND_TRIP + max(TO_CAMPUS, FROM_CAMPUS)` (`SeatDemand`) — quem só vai e
  quem só volta não ocupam o mesmo trecho. A frota é escolhida por um algoritmo guloso:
  1. Ordena os veículos da rota por capacidade decrescente.
  2. Aloca o de maior capacidade primeiro, até o limite dele.
  3. Se sobrar gente, busca entre os veículos restantes o de **menor** capacidade que ainda cubra
     o resto, e aloca também.
  4. Repete até cobrir todos os inscritos ou esgotar a frota da rota — nesse caso, o relatório
     marca capacidade insuficiente.
  - É uma heurística gulosa, não a combinação matematicamente ótima — suficiente pro porte de
    frota por rota.

### 4.4 Listas diárias

- **RN1** — Lista diária abre automaticamente às 00:00 (seg-sex) pra cada rota ativa.
  Idempotente: se já existe lista pra (rota, data), não recria.
- **RN2** — Lista fecha automaticamente no `closeTime` da rota (ver §3.5): `status=CLOSED`,
  `closedAt=now()`, gera relatório (snapshot dos inscritos ativos + veículo proposto), grava o
  aviso "Lista de hoje fechada" para a rota (push aos membros) e manda "Lista fechada" a cada
  inscrito.
- **RN3** — Entrar/sair de uma lista só é permitido com `status=OPEN`, **na lista de hoje e antes
  do `closeTime` da rota** (as três condições são checadas no use case, não só a flag) — fora disso, erro
  `LIST_CLOSED`. Exceção: lista reaberta ou criada pelo admin fora do horário (`manual_override`,
  RN24) dispensa só o `closeTime`; status e data continuam valendo. A regra mora numa função só,
  `DailyList.acceptsChangesAt`: ela decide a recusa e o campo `acceptingEntries` da
  `ListResponse`, que o app usa em vez de recalcular pelo `closeTime` — os dois nunca discordam.
- **RN4** — Uma inscrição por (usuário, lista) — reentrar numa lista onde o usuário já tem
  inscrição **reativa** o registro existente (idempotente, não gera conflito) e atualiza o
  `tripType` se vier diferente.
- **RN5** — Sair da lista é soft-delete (`isActive=false`) — nunca exclusão física. O aluno pode
  reentrar na mesma lista, no mesmo dia, enquanto ela estiver `OPEN`.
- **RN6** — Cada inscrição tem um `tripType`: `ROUND_TRIP` (padrão), `TO_CAMPUS` ou
  `FROM_CAMPUS`.
- A lista é **compartilhada**: `GET /api/lists/{id}/entries` é `authenticated()`, não
  `hasRole('ADMIN')`, e todo aluno vê quem mais embarca naquele dia — proposital. O e-mail de cada
  inscrito só vai na resposta quando quem pede é `ADMIN`; pra aluno, o campo some em vez de
  vazar — sem essa checagem o endpoint virava um diretório de contatos da turma, bastando chamar
  a API direto (a tela nunca exibia o campo, mas não exibir não protegia o dado no fio).
- **RN7** — Ao entrar na lista (criação ou reativação), dispara notificação FCM individual de
  confirmação — best-effort, falha no envio não propaga erro pro cliente.
- **RN29** — Entrar na lista exige **perfil completo**: `fullName`, `phone`, endereço completo
  (§4.9) e ao menos uma instituição. Sem isso o motorista fica com um nome na chamada e nenhuma
  forma de saber onde a pessoa embarca nem como falar com ela. O erro é
  `PROFILE_INCOMPLETE_FOR_LIST` e carrega **quais** campos faltam em `missing` — a mensagem
  genérica faria o aluno descobrir por tentativa, um campo por viagem perdida.
  `birthDate` e `course` **não** entram: descrevem a pessoa, não a operação do transporte.
  A regra vale **só pra quem ainda não está na lista** — quem já entrou o fez quando era
  permitido, e barrá-lo ali o expulsaria só por trocar ida por volta. A inclusão pelo admin
  (`POST /lists/{id}/entries/admin`, RN18) **não** herda a trava: é decisão dele, com o aluno na
  frente, e quase sempre é exatamente o aluno de cadastro pela metade que precisa dela.
- **RN12** — `users.expiryDate` é a validade da carteirinha física de transporte. Quando
  expirada, a conta é bloqueada: login retorna erro `ACCOUNT_EXPIRED` em vez de emitir o JWT, e
  entrar na lista revalida `expiryDate` de novo (necessário porque um JWT emitido antes da
  expiração continua válido por até 1h). `expiryDate = null` (comum em `ADMIN`) nunca expira.

### 4.5 Relatórios

- **RN8** — Todo fechamento (varredura ou manual) **gera ou recalcula** o relatório da lista, e a
  inclusão pelo admin numa lista fechada também recalcula (RN26). É sempre o **mesmo registro**
  (um relatório por lista): totais, snapshot dos inscritos ativos e veículo(s) proposto(s) (§4.3)
  são refeitos do zero e `generatedAt` passa a ser a hora do recálculo. Não há endpoint de edição
  manual. Falha ao gerar o relatório é registrada no log e não desfaz o fechamento nem a inclusão.
- **RN17** — `ADMIN` vê o histórico completo, paginado, ordenado pela **data da lista** (mais
  recente primeiro; empate pelo nome da rota) — não por `generatedAt`, senão um relatório
  recalculado pularia para o topo (`/api/reports/**`, só `ADMIN`). `STUDENT` usa endpoints
  próprios (`/api/me/reports`, só `STUDENT`, RF16): só relatórios de rotas das quais é membro
  **hoje** e com data da lista `>= hoje − 6` (7 datas contando hoje, relógio de Brasília). O filtro
  é do backend, sem query param. Relatório fora da janela, de rota que não é dele ou inexistente →
  o mesmo `404`, sem revelar que existe. O DTO do aluno é uma projeção do snapshot: de cada
  passageiro vão só nome, direção e `addedByAdmin` — nunca e-mail nem id.

### 4.6 Notificações

- **RN20** — Toda notificação enviada (automática ou manual) é persistida — histórico
  consultável por `ADMIN` (todas) e `STUDENT` (as gerais + as da própria rota). Envio manual é
  exclusivo do `ADMIN`, com escopo geral ou restrito a uma rota, e suporta imagem anexada. Upload
  de imagem é feito via proxy pelo backend: o admin manda a imagem, o backend sobe pro Cloudflare
  R2 (client S3-compatible) e guarda a URL pública. O payload do push FCM em si carrega só título
  e corpo — a imagem não vai no push (evitaria depender de processamento nativo específico por
  plataforma no cliente); ela aparece quando o destinatário abre o histórico no app.

- **RN25** — `ScheduledNotification` é um aviso recorrente de uma rota, cadastrado pelo `ADMIN`
  com frequência (`DAILY`/`WEEKDAYS`/`WEEKLY`), horário de envio e validade opcional em horas. A
  mesma varredura de 5 min despacha os que estão vencidos, no máximo **um envio por dia** por
  aviso (`lastSentAt`). Pode ser pausado sem perder o cadastro. `dayOfWeek` (só pra `WEEKLY`) segue
  `java.time.DayOfWeek`: 1 = segunda … 7 = domingo.

### 4.7 Trajeto

- **RN23** — Ações de trajeto (iniciar, checkpoint num ponto principal, finalizar) são
  exclusivas do `ADMIN` — não existe um papel de motorista separado. Um trajeto por lista do dia:
  o estado mora em `daily_lists.trip_started_at`/`trip_finished_at` e cada chegada vira uma linha
  em `trip_checkpoints`, com `UNIQUE (lista, parada, perna)` — a perna entra na chave porque a
  volta visita as mesmas paradas da ida, na ordem inversa; sem diferenciar por perna, o primeiro
  checkpoint da volta seria tratado como repetição da ida e ignorado em silêncio. O checkpoint é
  **idempotente**, tocar duas vezes não gera segunda chegada nem segundo aviso. Ponto principal é
  `stops.is_main_point`. Cada
  ação **persiste** o aviso além de disparar o push: push não deixa registro, e sem isso o aluno
  não veria nada. Checkpoint só é aceito em
  pontos marcados como principais (rodoviária + instituições da rota) — paradas comuns não geram
  checkpoint, só aparecem no mapa. Cada ação de trajeto grava o aviso no mural da rota e manda o
  push **só aos inscritos ativos** da lista do dia (`publishForList`), independente do `status` da lista (funciona mesmo com a lista já
  fechada — o embarque físico acontece depois do fechamento).
  - A perna (ida/volta) é **derivada**, não escolhida pelo admin: `daily_lists.outbound_finished_at`
    nulo = ainda na ida; preenchido = na volta. Checkpoint em todos os pontos principais da perna
    atual avança automaticamente — completar a ida abre a volta, completar a volta finaliza o
    trajeto — sem exigir um toque extra de confirmação pra algo que o sistema já sabe deduzir.
  - `finish` manual (saída de emergência, ônibus não completa o percurso) encerra **as duas**
    pernas de uma vez: preenche `outbound_finished_at` se ainda estiver vazio, e sempre preenche
    `trip_finished_at`.

- **RN30** — `stops.institution_id` (V32) diz qual instituição a parada serve, e **quem serve
  instituição é sempre ponto principal**. Até a V32 esse vínculo era adivinhado dentro de uma
  migration por `s.name LIKE i.name || '%'`, e nada no código da aplicação sabia recriá-lo:
  **toda rota criada depois da V20 nascia sem nenhum ponto principal**, e o checkpoint devolvia
  `STOP_NOT_MAIN_POINT` em todas elas. `is_main_point` continua sendo campo e não puro derivado
  porque a rodoviária é ponto principal sem ser instituição nenhuma. O `PATCH` da parada
  distingue "mover" de "mexer no vínculo": mandar as coordenadas sozinhas **não** desvincula a
  instituição.
- **RN31** — `stops.avg_minutes_from_start` (V33) guarda quanto o trajeto leva do início até
  cada parada, somando **1 min de embarque por parada**. Calculado no backend, não no app: o
  número só muda quando as paradas mudam, e calcular no aparelho faria cada aluno que abre a
  lista bater no OSRM pro mesmo resultado — o serviço público tem limite de uso. Recalculado a
  cada escrita de parada e ao **iniciar o trajeto** (rota anterior à V33 nasce com a coluna
  vazia). **Nulo é "não sei"** e a tela omite: zero o aluno leria como "o ônibus já chegou".
- **RN32** — O aluno **lê** o trajeto (`GET /api/trip/{listId}`) da rota em que ele está, e só
  dela — conduzir (iniciar/checkpoint/finalizar) continua exclusivo do `ADMIN` (RN23). A resposta
  traz `myStop`: **a parada da instituição dele**, com o tempo que falta. Dois alunos da mesma
  lista veem números diferentes, por isso o nome do destino vem junto — sem ele, quem compara com
  o colega conclui que o app está errado. Instituição sem parada declarada cai na última, com
  `fallback: true` pra tela avisar. O tempo sai da **diferença** entre os `avg_minutes_from_start`
  (RN31), nunca de uma chamada ao OSRM por consulta. Nulo quando não dá pra saber, na volta, e
  quando a conta daria negativo (o admin pulou um checkpoint) — tempo negativo na tela é pior que
  tempo nenhum.

### 4.9 Perfil do aluno

- **RN33** — O endereço é **estruturado** (`zip_code`, `street`, `neighborhood`, `city`, `state`,
  `street_number`, `complement`) desde a V31, preenchido por CEP no app. É dele que sai o ponto de
  embarque, e de texto livre ninguém deriva uma parada. Completo = CEP + rua + bairro + número;
  `complement` é opcional. O texto livre anterior virou `address_legacy` em vez de ser quebrado
  nos campos novos: separar rua de número a partir de texto livre produz endereço errado com cara
  de certo, que é o motorista parando no lugar errado.
- **RN34** — O que o aluno muda **sozinho**: endereço (`PUT /me/address`), telefone e curso
  (`PUT /me/profile`). O que ainda passa pela fila do admin: **nome e instituição** — é o que
  decide em qual transporte a pessoa entra. A separação existe porque a RN29 tornou o perfil
  pré-requisito da lista: sem ela, "complete seu perfil pra entrar na lista" seria uma parede que
  a própria pessoa não destrava, e ela perderia a viagem esperando aprovação de um telefone. Só um
  pedido pendente por vez (`409 PENDING_REQUEST_EXISTS`) — dois na fila deixariam o admin aprovar
  um sem saber do outro, e o segundo sobrescreveria o primeiro sem revisão. `ProfileUpdateRequest`
  guarda os campos pedidos, não um diff contra o valor atual: o cadastro pode mudar entre o pedido
  e a aprovação, e aplicar um diff velho sobrescreveria o que mudou no meio.

### 4.10 Carteirinha virtual

- **RN35** — A carteirinha mostra nome, instituição, curso e **apenas rua, número e bairro** do
  endereço. CEP e cidade ficam de fora: não identificam ninguém numa conferência presencial, e é
  uma tela que se aponta pra outra pessoa. **Não é documento oficial nem prova de matrícula** — o
  sistema sabe o que o aluno declarou e não valida vínculo com a instituição; a tela diz isso.
  Perfil incompleto ou aluno sem rota **não** emitem cartão pela metade: dizem o que falta.
  A carteirinha **não carrega data de validade própria**. `users.expiry_date` (RN12) já é a
  validade do transporte e já bloqueia a conta inteira quando vence — um aluno vencido não chega
  nem a abrir a tela. Escrever uma segunda validade ali criaria duas verdades sobre a mesma
  pergunta.

### 4.8 Sessão e segurança

- **RN10** — E-mail de usuário é único. Senha mínima de 6 caracteres.
- `POST /api/auth/google` só aceita o login quando o Google confirma `emailVerified=true` no ID
  token. Sem essa checagem, alguém cadastraria uma conta Google com o e-mail de outra pessoa e
  assumiria a conta dela por vínculo automático. Conta existente com o mesmo e-mail é **vinculada**
  ao Google (nunca duplicada — duas contas partiriam a lista do aluno entre elas), e o Google só
  prova **quem** é a pessoa: conta desativada pelo admin continua bloqueada por esse caminho
  também (mesmo `401` do login por senha), senão seria uma porta dos fundos pra contornar a
  desativação.
- **RN21** — Sessão longa: **não implementada**. Fica registrada como decisão adiada, não
  como comportamento existente (§3.3).
- Troca de e-mail (`POST /me/email/request` + `/me/email/confirm`) segue o mesmo padrão do reset
  de senha: só o hash do código de 6 dígitos é guardado, e emitir um código novo invalida os
  pedidos em aberto anteriores. O código é enviado pro e-mail **NOVO**, pra provar posse antes de
  trocar; depois de aplicar a troca, o e-mail **ANTIGO** recebe um aviso — se a conta foi
  sequestrada, é o único lugar onde o dono de verdade ainda pode notar e reagir. Diferente do
  reset de senha (fluxo anônimo, silencioso de propósito pra não vazar quem tem conta), aqui quem
  pede já está autenticado e já sabe o próprio e-mail — por isso reenviar código antes do
  `app.email-change.resend-cooldown-seconds` passar dá erro claro (`400 TOO_SOON`) em vez de
  responder sempre `{success:true}`.
- **RN22** — Recuperação de senha por **código de 6 dígitos** enviado por e-mail (não link: App
  Link exige domínio publicado e verificado, pendência de deploy — mesmo motivo do convite).
  `POST /api/auth/forgot-password` sempre responde `{success:true}`, mesmo se o e-mail não existir
  (não revela quais e-mails são cadastrados). `POST /api/auth/reset-password {email, code,
  newPassword}` troca a senha e queima o código. O código é hasheado no banco, vale por
  `app.password-reset.code-ttl-minutes`, é de uso único, tem limite de tentativas e emitir um novo
  invalida os anteriores.

---

## 5. Entidades

| Entidade | Contexto | Campos principais |
|---|---|---|
| `User` | `user` | `id`, `email`, `password` (hash), `role` (`ADMIN`\|`STUDENT`), `fullName`, `course?`, `institution?`, `phone?`, `address?`, `birthDate?`, `expiryDate?` |
| `PasswordResetRequest` | `passwordreset` | `id`, `userId`, `codeHash`, `expiresAt`, `attempts`, `usedAt?` |
| `ProfileUpdateRequest` | `profile` | `id`, `userId`, campos pedidos (`fullName?`, `phone?`, `address?`, `course?`, `institutionId?`, `birthDate?`), `status`, `rejectionReason?`, `reviewedBy?`, `reviewedAt?` |
| `ScheduledNotification` | `notification` | `id`, `routeId`, `title`, `body`, `frequency`, `sendAt`, `dayOfWeek?`, `durationHours?`, `lastSentAt?` |
| `TripCheckpoint` | `trip` | `id`, `dailyListId`, `stopId`, `leg`, `reachedAt` — único por (lista, parada, perna) |
| `UserStatusLog` | `user` | `id`, `userId`, `adminId`, `action`, `createdAt` — trilha de quem ativou/desativou |
| `Warning` | `warning` | `id`, `user`, `dailyList`, `reason`, `issuedBy`, `createdAt` |
| `RouteInviteCode` | `membership` | `id`, `routeId`, `code`, `expiresAt`, `revokedAt?`, `createdBy` |
| `RouteMember` | `membership` | `id`, `userId`, `routeId`, `joinedAt` — único por par |
| `UserInstitution` | `membership` | `id`, `userId`, `institutionId` — único por par |
| `Route` | `route` | `id`, `name`, `description?`, `isActive`, `closeTime` |
| `Institution` | `institution` | `id`, `name`, `address`, `latitude`, `longitude`, `routeId?` |
| `Vehicle` | `vehicle` | `id`, `routeId`, `type`, `capacity` |
| `Stop` | `stop` | `id`, `routeId`, `name`, `latitude`, `longitude`, `isMainPoint`, `order` |
| `DailyList` | `list` | `id`, `routeId`, `date`, `status` (`OPEN`\|`CLOSED`), `closedAt?`, `startedAt?`, `finishedAt?` |
| `ListEntry` | `list` | `id`, `userId`, `dailyListId`, `isActive`, `tripType` |
| `Report` | `report` | `id`, `dailyListId`, `generatedAt`, `totalEntries`, `snapshotData`, `proposedVehicles` |
| `Notification` | `notification` | `id`, `title`, `body`, `imageUrl?`, `scope` (`BROADCAST`\|`ROUTE`), `routeId?`, `sentBy`, `sentAt` |
| `DeviceToken` | `notification` | `id`, `userId`, `token`, `platform` |

---

## 6. Contratos de API

> Fonte: código (`infrastructure/web/**/*Controller.java` + `dto/`). Divergiu? O código vence —
> corrija esta tabela no mesmo PR.

| Método | Path | Acesso | Request | Response | Erros |
|---|---|---|---|---|---|
| POST | `/api/auth/login` | Público | `{email, password}` | `{token, fullName, role, email}` | `401` credenciais inválidas, `401` conta desativada |
| POST | `/api/auth/forgot-password` | Público | `{email}` | `{success:true}` (sempre) | — |
| POST | `/api/auth/reset-password` | Público | `{email, code, newPassword}` | `{success:true}` | `400` `INVALID_CODE` / `CODE_EXPIRED` / `TOO_MANY_ATTEMPTS` |
| POST | `/api/auth/signup` | Público | `{fullName, email, password}` | `{token, fullName, role, email}` | `400`, `409` |
| POST | `/api/auth/google` | Público | `{idToken}` | `{token, fullName, role, email}` | `401` |
| POST | `/api/routes/{routeId}/invite-codes` | ADMIN | `{expiresAt?}` | `{id, code, expiresAt}` | `404` |
| DELETE | `/api/routes/{routeId}/invite-codes/{codeId}` | ADMIN | — | `{success:true}` | `404` |
| GET | `/api/me/routes` | Autenticado | — | `RouteResponse[]` | — |
| POST | `/api/me/routes` | Autenticado | `{code}` | `RouteResponse` | `400` (`PROFILE_INCOMPLETE`), `404`, `410` |
| DELETE | `/api/me/routes/{routeId}` | Autenticado | — | `{success:true}` | `404` |
| DELETE | `/api/routes/{routeId}/members/{userId}` | ADMIN da rota | — | `{success:true}` (também desativa a inscrição na lista de hoje, se aberta; idempotente) | `403 NOT_YOUR_ROUTE` |
| GET | `/api/me` | Autenticado | — | `{id, fullName, email, role, hasPassword, hasGoogle}` | — |
| POST | `/api/me/password` | Autenticado | `{password}` | `{success:true}` | `400`, `409` |
| GET | `/api/users` / `/api/users/{id}` | ADMIN | — | `UserResponse[]` / `UserResponse` | `404` |
| GET | `/api/users/admins/count` | ADMIN | — | `{count}` | — |
| PATCH | `/api/users/{id}/role` | ADMIN | `{role: "ADMIN"\|"STUDENT"}` | `StudentProfileResponse` | `400 CANNOT_DEMOTE_SELF`, `400 LAST_ADMIN`, `400 INACTIVE_ACCOUNT`, `404` |
| PATCH | `/api/users/{id}/status` | ADMIN | `{active}` | `UserResponse` | `400 CANNOT_DEACTIVATE_ADMIN`, `400 CANNOT_DEACTIVATE_SELF`, `404` |
| POST | `/api/routes` | ADMIN | `{name, description?}` | `RouteResponse` | `409` nome duplicado |
| GET | `/api/routes` | Público | — | `RouteResponse[]` (só ativas) | — |
| GET | `/api/routes/{id}` | Público | — | `RouteResponse` | `404` |
| GET | `/api/routes/{id}/stops` | Autenticado | — | `StopResponse[]` (ordenadas) | — |
| POST | `/api/routes/{id}/stops` | ADMIN | `{name, latitude?, longitude?, sequence?}` | `StopResponse` | `400` |
| DELETE | `/api/routes/{id}/stops/{stopId}` | ADMIN | — | `success` | — |
| GET | `/api/routes/{id}/vehicles` | ADMIN | — | `VehicleResponse[]` | — |
| POST | `/api/routes/{id}/vehicles` | ADMIN | `{label, capacity}` | `VehicleResponse` | `400` |
| DELETE | `/api/routes/{id}/vehicles/{vehicleId}` | ADMIN | — | `success` | — |
| PATCH | `/api/institutions/{id}/route` | ADMIN | `{routeId?}` | `InstitutionResponse` | `404`, `409 INSTITUTION_ALREADY_LINKED` |
| GET | `/api/admin/stats` | ADMIN | — | `{activeStudents, enrolledToday, capacityToday, occupancyPercent, pendingProfileRequests, warningsToday}` | — |
| PATCH | `/api/routes/{id}` | ADMIN | `{name?, description?, closeTime?}` | `RouteResponse` | `404`, `409` nome duplicado |
| DELETE | `/api/routes/{id}` | ADMIN | — | `{success:true}` (soft-delete) | `404` |
| CRUD | `/api/institutions` | ADMIN (write) / Autenticado (read) | `{name, address, latitude, longitude, routeId?}` | `Institution[]` / `Institution` | `409 INSTITUTION_ALREADY_LINKED` |
| CRUD | `/api/routes/{id}/vehicles` | ADMIN | `{type, capacity}` | `Vehicle[]` / `Vehicle` | `404` |
| CRUD | `/api/routes/{id}/stops` | ADMIN (write) / Autenticado (read) | `{name, latitude, longitude, isMainPoint, order}` | `Stop[]` / `Stop` | `404` |
| GET | `/api/lists/today` | Autenticado | — | `ListResponse[]` (filtrado pela rota do usuário, se `STUDENT`; cada item traz `acceptingEntries`, RN3) | — |
| GET | `/api/lists/{id}` | Autenticado | — | `ListResponse` | `404`, `403 NOT_IN_ROUTE` (STUDENT fora da rota da lista) |
| POST | `/api/lists/{id}/entries` | Autenticado | `{tripType?}` (default `ROUND_TRIP`) | `201 EntryResponse` | `400 LIST_CLOSED`, `404`, `403 ACCOUNT_EXPIRED` |
| DELETE | `/api/lists/{id}/entries` | Autenticado | — | `{success:true}` | `400 LIST_CLOSED`, `404` |
| GET | `/api/lists/{id}/entries` | Autenticado | — | `EntryResponse[]` | `404` |
| POST | `/api/lists` | ADMIN | `{routeId, date, reason?}` (`reason` obrigatório para a lista de hoje depois do `closeTime`) | `201 ListResponse` | `400 REASON_REQUIRED`, `404`, `409 LIST_ALREADY_EXISTS` |
| GET | `/api/reports` | ADMIN | `?page&size` (padrão: data da lista desc, nome da rota asc) | `Page<ReportSummaryResponse>` | — |
| GET | `/api/reports/{id}` | ADMIN | — | `ReportDetailResponse` | `404` |
| GET | `/api/me/reports` | STUDENT | — | `StudentReportSummaryResponse[]` `{id, listDate, routeName, totalEntries}` (RN17) | — |
| GET | `/api/me/reports/{id}` | STUDENT | — | `StudentReportDetailResponse` `{id, listDate, routeName, totalEntries, roundTrip, toCampus, fromCampus, passengers[{fullName, tripType, addedByAdmin}], proposedVehicles[{label, capacity}], capacityShortfall}` | `404` (fora da janela, de outra rota ou inexistente) |
| POST | `/api/notifications/broadcast` | ADMIN | `{title, body, routeId?, durationHours?}` — sem `routeId` o aviso é **geral** (RF14, Tabela 4.12); com `routeId`, o admin precisa administrar a rota | `NotificationResponse` | `400 VALIDATION_ERROR`, `403 NOT_YOUR_ROUTE` |
| POST | `/api/notifications/upload-image` | ADMIN | multipart | `{imageUrl}` | — |
| GET | `/api/notifications` | Autenticado | `?page&size` | `Page<Notification>` (filtrado por escopo/rota) | — |
| POST | `/api/trip/{listId}/start` | ADMIN | — | `{success:true}` | `404` |
| POST | `/api/trip/{listId}/checkpoint/{stopId}` | ADMIN | — | `{success:true}` | `404` se stop não é ponto principal |
| POST | `/api/trip/{listId}/finish` | ADMIN | — | `{success:true}` | `404` |
| POST | `/api/devices/token` | Autenticado | `{token, platform}` | `{success:true}` | `400 VALIDATION_ERROR` |
| DELETE | `/api/devices/token` | Autenticado | `{token}` (opcional) | `{success:true}` | `400 VALIDATION_ERROR` (token vazio) |

**Códigos de erro em uso:** `EMAIL_ALREADY_EXISTS`, `ROUTE_ALREADY_EXISTS`/`ROUTE_NAME_CONFLICT`,
`INSTITUTION_ALREADY_LINKED`, `LIST_CLOSED`, `ACCOUNT_EXPIRED`, `VALIDATION_ERROR`,
`INTERNAL_SERVER_ERROR`.

---

## 7. Integrações Externas

- **Firebase Admin SDK** — push FCM. Credenciais via `FIREBASE_CREDENTIALS_PATH`; vazio desabilita
  o envio (a aplicação sobe do mesmo jeito, notificações só são logadas como puladas).
  Destinatários: aviso de rota → aparelhos dos membros da rota (Tabela 4.12, o aviso não chega a
  outras rotas); ação do trajeto → inscritos ativos da lista; mensagens individuais → só a pessoa.
  aviso geral (sem rota, RF14) → todos os aparelhos. Tokens que o FCM devolve como `UNREGISTERED` ou
  `INVALID_ARGUMENT` são apagados. Um token é de um aparelho: registrar um token que está com
  outra conta o transfere; `DELETE /api/devices/token {token}` remove só aquele aparelho (sem
  corpo, todos os da conta).
- **Resend** — e-mail de convite de cadastro e recuperação de senha. `RESEND_API_KEY` +
  `RESEND_FROM_EMAIL` (domínio verificado no Resend).
- **Cloudflare R2** (S3-compatible) — imagem de notificação, upload em proxy pelo backend.
  `R2_ACCOUNT_ID`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, `R2_BUCKET_NAME`,
  `R2_PUBLIC_BASE_URL`.
- **Google Maps Platform** (camada gratuita) — exibição de instituições/paradas no mapa do app;
  sem tracking em tempo real. Cota gratuita é um crédito mensal, não ilimitado — vigiar consumo
  se o número de rotas/instituições crescer.

---

## 8. Deploy

- Hospedado no Render (free tier). Anti-hibernação via workflow do GitHub Actions
  (`schedule: cron`, ~10min) fazendo `curl` num endpoint de health check.
- Política: `main` é produção — nenhuma integração externa (Resend, R2, Firebase) é mergeada sem
  ser validada de ponta a ponta contra o serviço real, não só mockada localmente.

---

## 9. Estratégia de Testes

- Unit tests por `*UseCaseImpl` com repositórios mockados (Mockito). Integração via
  `@SpringBootTest` contra o Postgres do compose/CI.
- **Quality gate de cobertura** — `jacoco-maven-plugin`, mecanismo de ratchet: cada PR compara a
  cobertura atual com `.coverage-baseline`; regressão falha o build, ganho não refletido no
  arquivo também falha (força atualizar o número no mesmo PR). Meta declarada de longo prazo:
  80% — o gate em si só exige não regredir.
- **Quality gate de tamanho de arquivo** — nenhum arquivo `.java` de produção tocado num PR passa
  de 300 linhas (checado em CI, só nos arquivos do diff — não é sweep completo do repo). Tarefas
  pequenas miram bem abaixo disso (~60 linhas), por julgamento de quem planeja/implementa, não
  por regra mecânica.
- Sem comentários no código, exceto pra explicar a correção de um bug muito específico.

---

## 10. Riscos e Dependências

| Risco | Impacto | Mitigação |
|---|---|---|
| Cota gratuita do Google Maps Platform não é ilimitada | Uso real pode gerar custo se o número de rotas/instituições crescer | Validar consumo estimado; monitorar no console do Google Cloud |
| Render free tier tem limites além de hibernação (CPU/RAM baixos, sem SLA) | Pode não aguentar carga real fora do escopo do TCC | Aceito como risco conhecido; migrar de plano é decisão futura |
| Resend e Cloudflare R2 sem histórico de uso no projeto | Falha de configuração só aparece em produção se não testado de ponta a ponta | Validar contra os serviços reais antes de mergear (§8) |
| `/api/lists/{id}/entries` sem restrição de papel | Qualquer autenticado (não só `STUDENT`) entra/sai de lista — pode ser intencional (admin também embarca) ou lacuna de segurança | Decidir explicitamente se deve virar `hasRole('STUDENT')` — ponto em aberto, não bloqueia |

---

## 11. O que NÃO fazer

- Não usar convenção de pacotes flat (`Models/`, `Controllers/`, `Services/` capitalizados) — a
  arquitetura é hexagonal (§3.1).
- Não editar uma migration já aplicada — mudança de schema é sempre uma migration nova.
- Não assumir que `POST /api/lists/{id}/entries` retorna conflito pra reinscrição — é reativação
  idempotente (§4.4).
- Não recriar um papel de motorista separado — trajeto é ação do `ADMIN` (§4.7).
- Não reintroduzir criação direta de conta admin — acesso administrativo é sempre concessão
  sobre uma conta que a própria pessoa já criou, nunca cadastro (§4.1, RN27).
- Não deixar `STUDENT` acessar relatório fora da janela de 7 dias (§4.5).
- Não vincular uma instituição a mais de uma rota ativa (§4.2).
- Não passar de 300 linhas por arquivo `.java` tocado num PR (§9).
- Não mergear na `main` uma integração externa só testada localmente/mockada (§8).
- Não bloquear a notificação de trajeto por status de lista fechada (§4.7).

---

## 8. Estado de implementação (2026-08-28)

Registro do que saiu do papel nesta rodada, pra a spec não descrever intenção como se fosse
comportamento.

### Implementado

- **RN15 — instituição como destino, não como rota.** `institutions.route_id` diz quais
  instituições uma rota atende; `user_institutions` diz as do aluno (pode ter várias), e
  `users.institution_id` guarda a principal, derivada dali por um único escritor. Uma rota
  atende **várias** instituições: em Formiga, IFMG e UNIFOR-MG dividem o mesmo transporte e a
  mesma lista, com o ônibus passando numa e depois na outra (RN23). A rota do aluno vem de
  `route_members`, não da instituição. `GET /api/lists/today` filtra pelas rotas do aluno, e
  `POST /entries` recusa lista de outra rota (`400 ROUTE_NOT_ALLOWED`) — filtrar só na listagem
  deixaria a API aceitando um POST direto.
- **RN16 — veículo proposto.** Algoritmo guloso em `VehicleAllocator` sobre a demanda do sentido
  mais cheio (`SeatDemand`), aplicado no fechamento e
  persistido em `reports.proposed_vehicles` / `reports.capacity_shortfall`. Capacidade **não** é
  teto de inscrição: é o que decide o transporte depois que o total de confirmados é conhecido.
- **RN18 — `openTime`/`closeTime` por rota**, editáveis, com varredura periódica de 5 min que
  abre e fecha a lista do dia.
- **RN24 — abrir/fechar manual com motivo obrigatório**, que vira notificação pra rota, e que a
  varredura respeita até o dia virar.
- **RN26 — inclusão tardia pelo admin** com advertência opcional (`warnings`).
- **RN25 — avisos recorrentes por rota** (`scheduled_notifications`), despachados pela varredura.
- Paradas (`stops`) com coordenadas, exibidas em mapa OpenStreetMap no app.

### Ainda não implementado

- Instituição sem rota vinculada deixa o aluno sem nenhuma lista visível. O comportamento é
  intencional (melhor que ver transporte alheio), mas não há aviso na tela explicando o motivo.
- Fuso: o servidor usa `app.timezone` (default `America/Sao_Paulo`); o app usa a hora do
  aparelho. Divergência entre os dois desalinha o countdown da tela com a decisão da API.
