# Backend SWIRI (Supabase)

## Estado atual

O schema base está versionado em
`supabase/migrations/00000000000000_swiri_base_schema.sql`, gerado em
20/12/2026 a partir da exportação de metadados do banco real (27 tabelas,
constraints, 55 policies RLS, funções `private`/`public`, grants de
tabela e de função, 13 triggers, índices e identity — consultas 1 a 6 e
complementares 7a a 7d). O
prefixo `00000000000000` faz a migração ordenar antes das demais, que são
aditivas (evidências, correlação, UEBA, contador, quota do assistente,
correções pontuais).

**Não execute a migração base no banco atual/produção** — os objetos já
existem lá. Ela existe para rebuild em projeto limpo/descartável.

Observação de projeto compartilhado: a exportação revelou objetos de
outro produto no mesmo projeto Supabase (ex.:
`private.pv_is_conversation_member`, tabelas `pv_*`), que não foram
incluídos. A recomendação da auditoria é um projeto Supabase dedicado ao
SWIRI.

## Verificação complementar (7a a 7d) — S-01 fechado quanto ao schema

As lacunas da primeira exportação foram resolvidas contra o banco real
em 20/12/2026 e a migração base foi atualizada para refletir o estado
fiel:

- **Triggers** — 13 triggers reais (nomes, momentos e eventos exatos),
  incluindo `updated_at` automático em 9 tabelas e a trilha de auditoria
  append-only com hash encadeado.
- **Índices** — todos os não-constraint exportados (61, incluindo únicos
  nomeados `(workspace_id, id)` e parciais) criados na migração base.
- **Identity** — `swiri_audit_events.id` é `GENERATED ALWAYS AS IDENTITY`.
- **Grants de EXECUTE** — verificação passou: UEBA
  (`swiri_refresh_behavior_profile`, 4 e 5 argumentos), quota de ingestão,
  contador público e rate limit só executáveis por `service_role`; quota
  do assistente e helpers de acesso por `authenticated`+`service_role`;
  funções de trigger sem grant. Nada exposto a `anon`.

Com isso, o achado **S-01 está fechado quanto a schema versionado fiel**
ao banco real. Pendência restante: provar o rebuild em projeto
descartável com teste negativo de isolamento (abaixo). Única inferência
mantida: a linha única do contador público (`id=1`), que a RPC lê e
atualiza.

## Como validar o rebuild

1. Criar um projeto Supabase descartável (ou banco local com `pgcrypto` e
   o schema `auth` simulado, incluindo `auth.users` e `auth.uid()`).
2. Aplicar as migrações em ordem, começando pela base
   (`00000000000000_swiri_base_schema.sql`).
3. Rodar os testes de isolamento: dois usuários em workspaces diferentes
   não podem ler/escrever dados um do outro (teste negativo de RLS);
   `viewer` não escreve; `analyst` não altera regras/integrações;
   credenciais e tabelas públicas negam acesso ao cliente; as Edge
   Functions devem responder `health` sem erro.
4. Só considerar o backend reproduzível quando o rebuild limpo passar
   nesses testes. Repetir a validação a cada migração nova relevante.

## Edge Functions

Código em `supabase/functions/`. Deploy é manual (dashboard ou CLI do
Supabase) e deve ser registrado com data e versão. Alterações em função sem
deploy correspondente **não** estão em produção — conferir antes de declarar
uma correção entregue. Em especial, a quota do assistente
(`swiri-assistant`) exige a migração
`20261220180100_swiri_assistant_quota.sql` aplicada **antes** do deploy da
função atualizada.

## Membros e convites (20/12/2026)

`supabase/migrations/20261220220000_swiri_workspace_invites.sql` cria a
tabela `swiri_workspace_invites` (token só como hash SHA-256, expiração
de 7 dias) e as RPCs `swiri_create_invite`, `swiri_accept_invite` e
`swiri_revoke_invite` (security definer, execute só para
`authenticated`). Escrita e leitura de convites são exclusivas do dono
do workspace; o aceite exige login com o mesmo email convidado.

**Ordem de aplicação:** executar esta migração no Supabase **antes** de
publicar o frontend com a seção Membros (`swiri-members.js`). Se o
frontend subir antes, a seção mostra mensagem clara de migração
pendente e o restante do console segue funcionando.
