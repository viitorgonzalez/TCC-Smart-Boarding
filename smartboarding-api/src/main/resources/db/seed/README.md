# db/seed

Dado de demonstracao. **Nao e schema** — o schema mora em `db/migration`.

## Por que separado

As contas criadas aqui tem a senha publicada no proprio `.sql`. Se o seed
estivesse em `db/migration`, bastaria esquecer uma configuracao no deploy pra
producao subir com administradores de credencial conhecida. Separando os
diretorios, o default e seguro: quem quiser o seed precisa pedir por ele.

Quem carrega: `application-dev.properties` (`spring.flyway.locations` inclui
`classpath:db/seed`), ativado pelo `run-local.sh`. Producao resolve so
`db/migration`.

## Credenciais

Senha de todas as contas do seed: `sb@2026` (hash Argon2id+pepper compartilhado entre elas).
Excecao: `vitor@student.com` usa `sb@2026@123` (hash proprio).

Os hashes valem com o **pepper publico de dev/teste**
(`unit-teste-pepper-fixo-de-32-caracteres-no-minimo`, o valor padrao do `.env.example`). Quem
grava esses hashes e o `V8__seed_dev_pepper.sql`: ele troca, por `UPDATE`, os hashes que o `V2`
inseriu (gerados com um pepper antigo), sem editar o `V2` — e so troca conta que ainda esta com o
hash original, entao senha redefinida localmente fica como esta. O `SeedPasswordHashesTest`
confere os dois hashes contra o pepper de dev. Com outro `PASSWORD_PEPPER` o login do seed falha:
use o de dev, ou o fluxo de "esqueci minha senha".

Perfil dos alunos (RN29: nome, telefone, endereco e instituicao): o `V2` nao gravava endereco, e
o `V9__seed_student_addresses.sql` completa, por `UPDATE`, o endereco de todos os alunos **menos a
`helena@student.com`**, que fica sem endereco **de proposito**: e a conta para mostrar o aviso de
perfil incompleto na demonstracao (monografia 4.7.4). Ela esta fora da lista do dia, entao o aviso
aparece na "Lista de hoje" no lugar do botao "Entrar na lista". O `V9` so preenche quem ainda esta
sem CEP. O `SeedProfilesIT` sobe o banco com o seed e confere as duas coisas.

## Nao edite o `.sql` depois de aplicado

O Flyway guarda o checksum do **conteudo** de cada migration ja aplicada e
recusa o boot se ele mudar — inclusive por causa de comentario. Como este
arquivo ja rodou em bancos de desenvolvimento por ai, mexer nele quebra o
ambiente de quem ja o aplicou, com:

```
Migration checksum mismatch for migration version 2
```

Por isso esta explicacao esta aqui e nao no cabecalho do `.sql`.

Se precisar mudar o dado de demonstracao, prefira **adicionar** um arquivo novo
(`V<n>__...sql`) em vez de editar este. Se nao houver jeito, quem ja aplicou
roda `mvn flyway:repair` ou recria a base (`docker compose down -v`).

> Excecao registrada: este arquivo foi reescrito junto com a squash de
> `db/migration` (V1..V35 -> V1..V9), antes de existir qualquer banco
> compartilhado -- mesmo motivo que já valia pra squash do schema. Quem tinha
> banco local de antes precisa `docker compose down -v`.

## Se um banco de producao recusar o boot

O Flyway reclamando de migration aplicada que nao existe localmente
("applied migration not resolved locally") num ambiente prod e o
comportamento desejado, nao um obstaculo a contornar: significa que aquela base
carrega as contas de demonstracao e nao deveria virar producao.
