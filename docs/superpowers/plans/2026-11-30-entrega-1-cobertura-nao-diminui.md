# Entrega 1 — Gate "cobertura não pode diminuir": plano de implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** O CI reprova qualquer PR ou push na `main` cuja cobertura de linhas caia em relação à versão anterior, na API e no app, além dos pisos fixos que já existem.

**Architecture:** Cada job mede a própria cobertura num arquivo de texto (`nome=cobertas/total`), publica esse arquivo como artifact e compara com o da versão anterior. A medição anterior vem do artifact da run do commit base; se ele não existir, o job roda os testes no commit base (num `git worktree`) e mede com os scripts atuais. Um script único, `scripts/coverage-compare.sh`, compara em inteiros e escreve a tabela do resumo.

**Tech Stack:** bash + awk (Git Bash no Windows, Ubuntu no CI), GitHub Actions, `gh` CLI, JaCoCo CSV, lcov.

**Spec:** `docs/superpowers/specs/2026-11-30-correcoes-pre-banca-design.md` §4.1 (e §3, linha 1).

## Global Constraints

- Métrica: cobertura de **linhas**. API: regra de negócio (`application`) e restante (mesmos excludes do `pom.xml`). App: global e lógica (`/providers/ /services/ /models/ /utils/`).
- "Versão anterior": `github.event.pull_request.base.sha` em PR; `github.event.before` em push na `main`.
- Comparação **exata** em inteiros: queda ⇔ `c_atual × t_anterior < c_anterior × t_atual`. Qualquer queda reprova; empate passa. Casa decimal só no resumo.
- Sem medição anterior disponível → rodar os testes no commit base. **Nunca pular a checagem.**
- **Não mudar** testes, filtros nem thresholds existentes (90/70 do JaCoCo; `MIN_PCT=35`, `MIN_LOGIC_PCT=45`, `MIN_FILES=80` do `coverage-gate.sh`).
- Caminhos do lcov normalizados (`\` → `/`) na medição do `coverage-gate.sh` e na medição nova, para funcionar no Windows (pedido do autor).
- Resumo da run: anterior, atual e diferença para cada medição.
- Resumo do PR: os números atuais de cobertura da API e do app, tirados da run do CI (pedido do autor).
- Commits convencionais, sem acento na mensagem, com trailer `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Branch `feature/cobertura-nao-diminui` (já criada a partir da `main` 235202a).

## Formato do arquivo de medição (contrato entre as tasks)

Texto LF, uma medição por linha, `nome=cobertas/total`, sem espaços:

```
api_regra_negocio=4321/4700
api_restante=2100/2800
```
```
app_global=3157/5254
app_logica=706/1077
```

## Review Focus

1. **Queda menor que a casa decimal** (ex.: 5000/10000 → 5000/10001): tem que reprovar mesmo com os dois lados mostrando "50.0%". Teste `compare_queda_invisivel_no_arredondamento_reprova` (Task 1).
2. **Medição sumida** (métrica no anterior que não existe no atual, ou vice-versa, ou total 0 no atual): não pode passar em silêncio. Testes `compare_metrica_ausente_e_erro` e `compare_total_zero_e_erro` (Task 1).
3. **lcov gerado no Windows** (`SF:lib\core\...`): o gate e a medição contam a lógica igual ao Linux. Testes `gate_conta_logica_com_barra_invertida` e `app_measure_normaliza_barras` (Task 2).
4. **Artifact do commit base inexistente** (primeira run depois do merge; artifact expirado): o job mede rodando os testes no commit base. Exercitado de verdade no próprio PR desta entrega, porque nenhuma run da `main` publicou artifact ainda (Task 4, Step 3).
5. **Classe aninhada / pacote com nome parecido** (`...application...` dentro de outro segmento, `SmartboardingApiApplication$Inner`): a separação regra × restante segue exatamente os `includes`/`excludes` do `pom.xml`. Teste `api_measure_segue_excludes_do_pom` (Task 3).

---

### Task 1: Script de comparação

**Files:**
- Create: `scripts/coverage-compare.sh`
- Create: `scripts/tests/coverage-scripts.test.sh` (runner único dos testes de script, com `assert_eq`, `assert_exit` e um contador; sai 1 se algum falhar)

**Interfaces:**
- Produces: `scripts/coverage-compare.sh ANTERIOR ATUAL` → stdout: tabela markdown `| Medição | Anterior | Atual | Diferença |`, uma linha por medição do ATUAL, porcentagem com 1 casa (`LC_ALL=C`), diferença em p.p. com sinal (`+0.3 p.p.`), linha que caiu marcada com `❌`. Exit 0 = nada caiu; 1 = alguma caiu; 2 = arquivo inválido (medição ausente em um dos lados, total 0 no atual, linha fora do formato).

- [ ] **Step 1: Testes que falham**

No runner, com arquivos temporários (`mktemp -d`):

```bash
compare_igual_passa:            ant "x=10/20"  atu "x=10/20"        → exit 0
compare_subida_passa:           ant "x=10/20"  atu "x=11/20"        → exit 0, stdout contém "| x | 50.0% | 55.0% | +5.0 p.p. |"
compare_queda_reprova:          ant "x=10/20"  atu "x=9/20"         → exit 1, stdout contém "❌"
compare_queda_invisivel_no_arredondamento_reprova:
                                ant "x=5000/10000" atu "x=5000/10001" → exit 1
compare_mais_linhas_mesma_razao_passa: ant "x=10/20" atu "x=20/40" → exit 0
compare_metrica_ausente_e_erro: ant "x=1/2"    atu "x=1/2\ny=1/2"   → exit 2
compare_total_zero_e_erro:      ant "x=1/2"    atu "x=0/0"          → exit 2
compare_varias_uma_cai_reprova: ant "a=1/2\nb=1/2" atu "a=2/2\nb=0/2" → exit 1
```

- [ ] **Step 2: Rodar e ver falhar**

Run: `bash scripts/tests/coverage-scripts.test.sh`
Expected: falhas com "No such file" / exit errado para os 8 casos; runner sai 1.

- [ ] **Step 3: Implementar `scripts/coverage-compare.sh`**

`set -euo pipefail`, `export LC_ALL=C`. Lê os dois arquivos com `awk` (ignora linha vazia e `\r` final). Comparação em aritmética inteira do bash (`$((c_a * t_p < c_p * t_a))`); porcentagem e diferença só para exibição.

- [ ] **Step 4: Rodar e ver passar**

Run: `bash scripts/tests/coverage-scripts.test.sh`
Expected: `8 passaram, 0 falharam`, exit 0.

- [ ] **Step 5: Commit**

```bash
git add scripts/coverage-compare.sh scripts/tests/coverage-scripts.test.sh
git commit -m "ci: script que compara cobertura com a versao anterior"
```

### Task 2: Medição do app e normalização de caminhos no gate

**Files:**
- Create: `smartboarding_app/scripts/coverage-lib.sh` — `medir LCOV FILTRO` (o mesmo awk do gate de hoje, mas casando o filtro contra o `SF:` com `\` trocado por `/`) e `PASTAS_LOGICA="/providers/ /services/ /models/ /utils/"`.
- Modify: `smartboarding_app/scripts/coverage-gate.sh` — passa a fazer `source` da lib e usar `medir`/`PASTAS_LOGICA` dela; thresholds, checagem de 1 h e mensagens **inalterados**.
- Create: `smartboarding_app/scripts/coverage-measure.sh [LCOV]` (default `coverage/lcov.info`) → imprime `app_global=c/t` e `app_logica=c/t`.
- Modify: `scripts/tests/coverage-scripts.test.sh`

**Interfaces:**
- Consumes: formato de medição (topo).
- Produces: `smartboarding_app/scripts/coverage-measure.sh` usado pela Task 4.

- [ ] **Step 1: Testes que falham**

Fixture gerada no teste: um lcov com 3 arquivos — `lib\core\providers\a.dart` (LF:10 LH:8), `lib/features/x/services/b.dart` (LF:10 LH:5), `lib\features\x\screens\c.dart` (LF:20 LH:2).

```bash
app_measure_normaliza_barras:   coverage-measure.sh fixture → "app_global=15/40" e "app_logica=13/20"
app_measure_mesmo_resultado_com_barra_normal:  mesma fixture com "/" → saída idêntica
gate_conta_logica_com_barra_invertida:
  MIN_FILES=1 MIN_PCT=0 MIN_LOGIC_PCT=0 coverage-gate.sh fixture
  → exit 0 e stdout contém "Cobertura lógica:  65.0% (13/20 linhas, 2 arquivos)"
```

- [ ] **Step 2: Rodar e ver falhar**

Run: `bash scripts/tests/coverage-scripts.test.sh`
Expected: os 3 casos novos falham (o gate imprime `0.0% (0/0 linhas, 0 arquivos)`); os 8 da Task 1 passam.

- [ ] **Step 3: Implementar lib, measure e refatorar o gate**

- [ ] **Step 4: Rodar e ver passar**

Run: `bash scripts/tests/coverage-scripts.test.sh`
Expected: `11 passaram, 0 falharam`.

- [ ] **Step 5: Gate real no Windows, sem truque**

Run (de `smartboarding_app/`): `flutter test --coverage > /dev/null && ./scripts/coverage-gate.sh && ./scripts/coverage-measure.sh`
Expected: gate passa direto no lcov com `\` (lógica ≈ 65.6%, 45 arquivos), e o measure imprime as duas linhas com os mesmos números do gate.

- [ ] **Step 6: Commit**

```bash
git add smartboarding_app/scripts/ scripts/tests/coverage-scripts.test.sh
git commit -m "ci(app): gate e medicao de cobertura entendem caminho do Windows"
```

### Task 2b: Relógio fixo na suíte do app (adicionada na execução, decisão do autor)

Achado: a mesma árvore do app mediu 3157/5254 por volta de 11:55 e 3156/5254 depois do
meio-dia — código que lê `DateTime.now()` cobre linhas diferentes conforme a hora, e o gate
exato reprovaria PR sem mudança.

**Files:**
- Modify: `smartboarding_app/pubspec.yaml` (`clock` vira dependência direta, versão já resolvida no lock)
- Modify: os 6 usos de `DateTime.now()` em `lib/` → `clock.now()` (sem mudança de comportamento)
- Create: `smartboarding_app/test/flutter_test_config.dart` — `testExecutable` roda a suíte dentro de `withClock(Clock.fixed(<instante fixo>), ...)`
- Create: `smartboarding_app/test/unit/fixed_clock_test.dart`

- [ ] **Step 1: Teste que falha** — `a suite roda com o relogio fixo`: `expect(clock.now(), instanteFixo)` e `expect(DateTime.now(), isNot(instanteFixo))` (prova que é o `clock` que está fixo).
- [ ] **Step 2: Ver falhar** — sem o config, `clock.now()` é o relógio real.
- [ ] **Step 3: Config + troca dos 6 usos.**
- [ ] **Step 4: Suíte inteira verde + `flutter analyze` limpo.** Testes que montavam data com `DateTime.now()` passam a usar `clock.now()`.
- [ ] **Step 5: Determinismo** — `coverage-measure.sh` em duas rodadas dá exatamente a mesma saída; registrar os números.
- [ ] **Step 6: Commit** `test(app): suite roda com relogio fixo e a cobertura deixa de variar com a hora`

### Task 3: Medição da API

**Files:**
- Create: `smartboarding-api/scripts/coverage-measure.sh [CSV]` (default `target/site/jacoco/jacoco.csv`) → imprime `api_regra_negocio=c/t` e `api_restante=c/t`.
- Modify: `scripts/tests/coverage-scripts.test.sh`

**Interfaces:**
- Produces: `smartboarding-api/scripts/coverage-measure.sh`, usado pela Task 4.

Regras, espelhando o `pom.xml` (colunas do CSV: `$2` PACKAGE, `$3` CLASS, `$8` LINE_MISSED, `$9` LINE_COVERED; total = missed + covered):
- **regra de negócio:** pacote com o segmento `application` (`(^|\.)application(\.|$)`).
- **restante:** todo o resto, **menos** pacote com segmento `dto` ou `entity`, pacote que contém `infrastructure.config` como segmentos, e classe `SmartboardingApiApplication` ou `SmartboardingApiApplication.*` (aninhada) no pacote raiz.

- [ ] **Step 1: Teste que falha**

Fixture CSV com cabeçalho real e uma linha por caso (missed,covered de linha):
`...application.list,ListUseCaseImpl` 1,9 · `...application.list,ListUseCaseImpl.Inner` 0,5 · `...infrastructure.web.list.dto,ListResponse` 3,0 · `...domain.list.entity,DailyList` 4,0 · `...infrastructure.config,SecurityConfig` 5,0 · `com.smartboarding.smartboarding_api,SmartboardingApiApplication` 2,0 · `...infrastructure.web.list,ListController` 2,8 · `...applicationx.foo,Bar` 1,1

```bash
api_measure_segue_excludes_do_pom → "api_regra_negocio=14/15" e "api_restante=9/12"
```

- [ ] **Step 2: Rodar e ver falhar**

Run: `bash scripts/tests/coverage-scripts.test.sh` — Expected: o caso novo falha; os 11 anteriores passam.

- [ ] **Step 3: Implementar**

- [ ] **Step 4: Rodar e ver passar**

Run: `bash scripts/tests/coverage-scripts.test.sh` — Expected: `12 passaram, 0 falharam`.

- [ ] **Step 5: Conferir contra o JaCoCo real**

Run (de `smartboarding-api/`): `./mvnw -B -q test > /dev/null; ./scripts/coverage-measure.sh`
Expected: duas linhas; `api_regra_negocio` ≥ 90% e `api_restante` ≥ 70% (senão o `verify` já reprovaria — se der abaixo, o filtro está errado). Anotar os números no ledger.

- [ ] **Step 6: Commit**

```bash
git add smartboarding-api/scripts/coverage-measure.sh scripts/tests/coverage-scripts.test.sh
git commit -m "ci(api): medicao de cobertura no formato do gate de queda"
```

### Task 4: Baseline e workflow

**Files:**
- Create: `scripts/coverage-baseline.sh JOB BASE_SHA SAIDA` (`JOB` = `api` | `app`)
- Modify: `.github/workflows/ci.yml`

**Interfaces:**
- Consumes: `scripts/coverage-compare.sh` (Task 1), `smartboarding_app/scripts/coverage-measure.sh` (Task 2), `smartboarding-api/scripts/coverage-measure.sh` (Task 3).
- Produces: artifacts `coverage-api` (arquivo `coverage-api.txt`) e `coverage-app` (`coverage-app.txt`).

`coverage-baseline.sh`:
1. Tenta o artifact: `gh run list --workflow ci.yml --commit BASE_SHA --status success --json databaseId -L 1`, depois `gh run download <id> -n coverage-JOB`. Achou → copia para `SAIDA`, imprime `baseline: artifact da run <id>`.
2. Senão: `git worktree add --detach "$RUNNER_TEMP/base" BASE_SHA`, roda os testes lá (api: `./mvnw -B --no-transfer-progress test`; app: `flutter pub get && flutter test --coverage`) e mede com o script **atual** (`$GITHUB_WORKSPACE/.../coverage-measure.sh <relatório do base>`), imprime `baseline: medido rodando os testes em <sha7>`.
3. Falhou nos dois → exit 1 (o job reprova; nunca pula).

`ci.yml` (nos dois jobs):
- `permissions: { contents: read, actions: read }` no topo do workflow; `GH_TOKEN: ${{ github.token }}` nos steps que usam `gh`.
- Depois dos testes (e do `coverage-gate.sh` no app): step **Medir cobertura** → `coverage-JOB.txt`; step **Medição anterior** com `BASE_SHA` = `github.event.pull_request.base.sha` em PR, `github.event.before` em push; step **Cobertura não pode diminuir** → `coverage-compare.sh anterior atual | tee -a "$GITHUB_STEP_SUMMARY"`, com o exit do compare (`set -o pipefail`); step `actions/upload-artifact@v4` de `coverage-JOB.txt`.
- Os dois steps antigos "Cobertura (resumo)" saem (a tabela nova os substitui).
- No job `api`, um step antes dos testes: `bash scripts/tests/coverage-scripts.test.sh` (working-directory `.`).

- [ ] **Step 1: Teste local do fallback do baseline (API)**

Run (raiz, Git Bash): `RUNNER_TEMP=$(mktemp -d) GITHUB_WORKSPACE=$PWD bash scripts/coverage-baseline.sh api 235202a /tmp/base-api.txt && cat /tmp/base-api.txt`
Expected: `baseline: medido rodando os testes em 235202a` (a `main` ainda não tem artifact) e duas linhas `api_*`. Remover o worktree depois (`git worktree remove --force`).

- [ ] **Step 2: Editar o `ci.yml`, commitar e abrir o PR**

```bash
git add scripts/coverage-baseline.sh .github/workflows/ci.yml
git commit -m "ci: reprova se a cobertura cair em relacao a versao anterior"
git add docs/superpowers/specs/2026-11-30-correcoes-pre-banca-design.md docs/superpowers/plans/2026-11-30-etapa-0-fechar-pr-13.md docs/superpowers/plans/2026-11-30-entrega-1-cobertura-nao-diminui.md
git commit -m "docs: design das correcoes pre-banca e planos das etapas 0 e 1"
git push -u origin feature/cobertura-nao-diminui
```

PR com o template do repo preenchido (`gh pr create --body-file`), seção **Cobertura** com placeholder até o Step 4.

- [ ] **Step 3: CI do PR — caminho do fallback**

Run: `gh pr checks <n> --watch`
Expected: API e App `pass`; no log de cada job, `baseline: medido rodando os testes em 235202a`; resumo da run com a tabela anterior/atual/diferença para as 4 medições; artifacts `coverage-api` e `coverage-app` publicados.

- [ ] **Step 4: Caminho do artifact**

Run (raiz): `GH_TOKEN=$(gh auth token) RUNNER_TEMP=$(mktemp -d) GITHUB_WORKSPACE=$PWD bash scripts/coverage-baseline.sh app <sha do head do PR> /tmp/base-app.txt`
Expected: `baseline: artifact da run <id>` e o mesmo conteúdo do artifact da run.

- [ ] **Step 5: Prova de que uma queda reprova no CI**

Branch descartável `tmp/prova-queda-cobertura` a partir deste PR, apagando um arquivo de teste unitário do app (ex.: `test/unit/date_format_test.dart`); PR **draft** contra `feature/cobertura-nao-diminui`.
Expected: job App `fail` no step "Cobertura não pode diminuir" com `❌` em `app_logica` ou `app_global`. Depois: fechar o draft e apagar a branch (`gh pr close <n> --delete-branch`). Registrar o link da run no ledger.

- [ ] **Step 6: Resumo do PR com os números atuais**

Preencher a seção **Cobertura** do body (`gh pr edit <n> --body-file`) com a tabela da run verde do Step 3 (API regra de negócio, API restante, app global, app lógica: cobertas/total e %), o link da run e o link da run do Step 5 como evidência de que a queda reprova.
