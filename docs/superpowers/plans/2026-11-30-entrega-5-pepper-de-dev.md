# Entrega 5 — e2e com pepper fixo de dev/teste: plano de implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** As contas do seed (`sb@2026`) passam a logar com um pepper público de dev/teste, o `e2e.yml` usa esse pepper, e a API se recusa a subir com ele fora dos perfis `local`/`dev`/`test`.

**Architecture:** O valor público fica numa constante da API (`DevPasswordPepper.VALUE`), igual ao que o `pom.xml` já fixa para o Surefire. O bean `passwordEncoder` chama `DevPasswordPepper.assertAllowed(pepper, perfisAtivos)` antes de montar o encoder: com o pepper de dev e um perfil fora da lista de permissão (ou nenhum perfil), estoura `IllegalStateException` no boot. Os hashes do seed são trocados por uma migration de seed **nova** (`db/seed/V8__seed_dev_pepper.sql`) com `UPDATE`, sem editar a `V2`.

**Tech Stack:** Java 21, Spring Boot 4, JUnit 5 + AssertJ, Flyway, GitHub Actions.

**Spec:** `docs/superpowers/specs/2026-11-30-correcoes-pre-banca-design.md` §4.5. Antiobjetivos §1: credencial real no repositório; o pepper de dev/teste conseguir valer em produção.

## Decisões do builder (para o autor confirmar na revisão)

1. **Seed por `UPDATE` em `V8`, não editando a `V2`.** O `db/seed/README.md` proíbe editar o `.sql` já aplicado, porque o checksum do Flyway quebra o boot de quem já tem o banco. Uma `V8` nova com `UPDATE users SET password = <novo> WHERE password = <hash antigo>` regera os hashes num banco novo e num banco existente, e não toca conta cuja senha já foi trocada. A `V8` fica fora de produção, como a `V2` (só o perfil `dev` carrega `db/seed`). Consequência: a próxima migration de schema passa a ser `V9`.
2. **Lista de permissão estrita.** Todo perfil ativo tem que estar em `local`/`dev`/`test`, e precisa existir ao menos um. Assim `prod,dev` é recusado: o `prod` presente basta para travar.
3. **O valor é o do Surefire** (`unit-teste-pepper-fixo-de-32-caracteres-no-minimo`), como o design decidiu. O pepper das ITs (Failsafe) continua outro: ele não é usado com o seed e não é pepper de dev.

## Ponto aberto para o autor

O design justifica a lista de permissão assim: travar só no `prod` não protegeria um deploy que esqueça o `SPRING_PROFILES_ACTIVE`. Mas o padrão do `application.properties` é `${SPRING_PROFILES_ACTIVE:local}`: um deploy que esqueça a variável sobe com `local` ativo, e `local` está na lista. A trava pega `prod`, qualquer outro perfil explícito e `SPRING_PROFILES_ACTIVE=` vazio, mas **não** o esquecimento. Para fechar esse caso seria preciso trocar o padrão de perfil, o que muda o `run-local.sh`, o README e o fluxo de todo mundo, e fica fora desta entrega. O plano mantém a trava como decidida e escreve essa limitação na spec da API.

## Global Constraints

- Nenhuma credencial real no repositório; o pepper de dev é público **de propósito** e documentado como tal.
- Falha no boot (fail fast), na mesma convenção do mínimo de 32 bytes do `PepperedPasswordEncoder`.
- Nunca editar migration já aplicada (`V2__seed_data.sql` fica intacta).
- Cobertura não cai (`api_restante` ≥ main); nenhum arquivo acima de 300 linhas.
- Branch `fix/e2e-pepper-de-dev` a partir da `main` 1bd750e; PR para `main`.

## Review Focus

1. **`prod` junto de um perfil permitido** (`prod,dev`): o pepper de dev não pode valer. Coberto por `recusaComProdMesmoJuntoDeDev` (Task 1).
2. **Nenhum perfil ativo** (`SPRING_PROFILES_ACTIVE=` vazio): recusa. Coberto por `recusaSemPerfil` (Task 1).
3. **Pepper real com `prod`** não pode ser afetado pela trava. Coberto por `pepperRealSobeEmProd` (Task 1).
4. **O bean não chamar a trava** (a lógica existir mas não estar ligada no boot). Coberto por `beanRecusaPepperDeDevEmProd` (Task 1), que monta o bean pelo `SecurityConfig`.
5. **Hash do seed não bater com o pepper** (gerado com valor errado, ou o Surefire trocando o pepper na hora de gerar). Coberto por `seedLogaComPepperDeDev` (Task 2), que lê a `V8` e confere `sb@2026` e `sb@2026@123` com a constante, não com variável de ambiente.

---

### Task 1: Pepper de dev e a trava de perfil

**Files:**
- Create: `smartboarding-api/src/main/java/com/smartboarding/smartboarding_api/infrastructure/auth/DevPasswordPepper.java`
- Modify: `smartboarding-api/src/main/java/com/smartboarding/smartboarding_api/infrastructure/config/SecurityConfig.java` (bean `passwordEncoder` recebe também `Environment`)
- Test: `smartboarding-api/src/test/java/com/smartboarding/smartboarding_api/infrastructure/auth/DevPasswordPepperTest.java`

**Interfaces:**
- Produces: `public static final String DevPasswordPepper.VALUE = "unit-teste-pepper-fixo-de-32-caracteres-no-minimo"`; `public static void assertAllowed(String pepper, String[] activeProfiles)` — estoura `IllegalStateException("O pepper público de dev/teste só vale com os perfis local, dev ou test (ativos: <lista>)")` quando `pepper` é o de dev e algum perfil ativo está fora de `{local, dev, test}` ou nenhum está ativo; qualquer outro pepper passa direto.

- [ ] **Step 1: Testes**
  - `aceitaComLocalDevOuTest`: `{"local"}`, `{"dev"}`, `{"test"}`, `{"local","dev"}` → não lança.
  - `recusaComProd`: `{"prod"}` → lança, mensagem contém `local, dev ou test`.
  - `recusaComOutroPerfil`: `{"staging"}` → lança.
  - `recusaSemPerfil`: `{}` → lança.
  - `recusaComProdMesmoJuntoDeDev`: `{"prod","dev"}` → lança.
  - `pepperRealSobeEmProd`: pepper qualquer de 32+ bytes com `{"prod"}` → não lança.
  - `beanRecusaPepperDeDevEmProd`: `MockEnvironment` com perfil `prod`, `new SecurityConfig().passwordEncoder(DevPasswordPepper.VALUE, env)` → lança (o `SecurityConfig` não tem dependências no construtor).
  - `surefireUsaOPepperDeDev`: `System.getenv("PASSWORD_PEPPER")` == `DevPasswordPepper.VALUE` — guarda que mantém um só pepper público (o do `pom.xml`).
- [ ] **Step 2:** `./mvnw -q test -Dtest=DevPasswordPepperTest` → falha de compilação (classe não existe).
- [ ] **Step 3:** Implementar `DevPasswordPepper` e ligar no bean.
- [ ] **Step 4:** Mesmo comando → PASS. Mutação: tirar a chamada do bean → `beanRecusaPepperDeDevEmProd` falha; restaurar. Commit `feat(api): pepper publico de dev travado fora de local/dev/test`.

### Task 2: Hashes do seed com o pepper de dev

**Files:**
- Create: `smartboarding-api/src/main/resources/db/seed/V8__seed_dev_pepper.sql`
- Test: `smartboarding-api/src/test/java/com/smartboarding/smartboarding_api/infrastructure/auth/SeedPasswordHashesTest.java`

**Interfaces:**
- Consumes: `DevPasswordPepper.VALUE`, `PepperedPasswordEncoder`.

- [ ] **Step 1: Teste** `seedLogaComPepperDeDev`: lê `db/seed/V8__seed_dev_pepper.sql` do classpath, extrai os dois hashes (regex `\$argon2id\$[^']+`) e confere com `new PepperedPasswordEncoder(DevPasswordPepper.VALUE)`: o primeiro bate com `sb@2026`, o segundo com `sb@2026@123`. Também `v2ContinuaIntacta`: o hash compartilhado antigo (`...Dbh9QDoCbk5sXcTCOMEN7g...`) ainda está na `V2` (a `V8` depende dele no `WHERE`).
- [ ] **Step 2:** Rodar → falha (arquivo não existe).
- [ ] **Step 3:** Gerar os dois hashes com um teste descartável (`System.out.println(new PepperedPasswordEncoder(DevPasswordPepper.VALUE).encode("sb@2026"))`, idem `sb@2026@123`), **não commitado** — o valor vem da constante, então o Surefire não interfere. Escrever a `V8`:
  - `UPDATE users SET password = '<novo compartilhado>' WHERE password = '<antigo compartilhado da V2>';`
  - `UPDATE users SET password = '<novo do vitor>' WHERE email = 'vitor@student.com' AND password = '<antigo do vitor da V2>';`
- [ ] **Step 4:** Rodar → PASS. `./mvnw verify` (as ITs com Testcontainers não carregam `db/seed`; confirmar que continuam verdes). Commit `fix(api): hashes do seed com o pepper publico de dev`.

### Task 3: e2e, `.env.example` e docs

**Files:**
- Modify: `.github/workflows/e2e.yml` (`PASSWORD_PEPPER=unit-teste-pepper-fixo-de-32-caracteres-no-minimo` no lugar do `openssl rand`; comentário de topo: o login do seed passa a funcionar, o único impedimento para rodar automático continua sendo o emulador)
- Modify: `smartboarding-api/.env.example` (o valor padrão vira o pepper de dev, com aviso: público, só para local/dev/test, a API recusa subir com ele em outro perfil; produção gera com `openssl rand -hex 32`; quem já tinha outro pepper local troca para este ou usa "esqueci minha senha")
- Modify: `smartboarding-api/src/main/resources/db/seed/README.md` (seção Credenciais: os hashes valem com o pepper de dev desde a `V8`)
- Modify: `smartboarding-api/docs/spec.md` (parágrafo da senha, linha ~106: pepper de dev público, a trava e a limitação do perfil padrão `local` descrita acima)

- [ ] **Step 1:** Editar os quatro arquivos. Verificação: `grep -n "openssl rand -hex 32" .github/workflows/e2e.yml` mostra só o `JWT_SECRET`; `grep -c "unit-teste-pepper" .github/workflows/e2e.yml smartboarding-api/.env.example` → 1 e 1.
- [ ] **Step 2:** Verificação manual local (o autor também pode fazer): `.env` com o pepper de dev, `docker compose up -d`, `./run-local.sh`, `curl -X POST :8080/api/auth/login -d '{"email":"fernanda@student.com","password":"sb@2026"}'` → 200 com token. E `SPRING_PROFILES_ACTIVE=prod ./run-local.sh` → boot falha com a mensagem da trava.
- [ ] **Step 3:** Commit `docs: pepper de dev no e2e, no .env.example e na spec` (junto, este plano).

### Task 4: PR

- [ ] **Step 1:** `./mvnw verify` verde e cobertura da API (`api_regra_negocio`, `api_restante`) sem queda; push; PR com o template e a tabela de cobertura.
- [ ] **Step 2:** Responder no thread do `e2e.yml:44` (PR em que o comentário foi feito) com o link deste PR.
- [ ] **Step 3:** `gh pr checks <n> --watch` → API e App `pass`; no log, `baseline: artifact da run <id da main>`.
