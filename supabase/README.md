# Backend SWIRI (Supabase)

## Estado atual

O schema base está versionado em
`supabase/migrations/00000000000000_swiri_base_schema.sql`, gerado em
20/12/2026 a partir da exportação de metadados do banco real (27 tabelas,
constraints, 55 policies RLS, funções `private`/`public` e grants). O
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

## Lacunas conhecidas da migração base

A exportação cobriu tabelas, colunas, constraints, policies, funções e
grants de tabela. Não cobriu:

- **Triggers** — os da migração base são inferidos das funções de trigger
  exportadas (`swiri_audit_hash`, `swiri_audit_immutable`,
  `swiri_seed_workspace_catalog`, `swiri_set_updated_at`,
  `swiri_prevent_workspace_owner_change`). Validar nomes, tabelas-alvo,
  momento e eventos contra `pg_trigger` do banco real.
- **Índices não-constraint** — parte existe nas migrações posteriores de
  índices; conferir divergência com o banco real.
- **Sequências/identity** — `swiri_audit_events.id` é `bigint` sem default
  exportado; validar se há sequence/identity no banco real.
- **Grants de EXECUTE das funções** — os da migração base são o mínimo
  seguro inferido. Validar contra `information_schema.routine_privileges`
  / `pg_proc.proacl`, em especial
  `swiri_refresh_behavior_profile(uuid,text,text,text)` (4 argumentos, sem
  revogação versionada; a versão de 5 argumentos já é só `service_role`),
  `swiri_register_public_access` e `swiri_public_counter_consume`.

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
4. Conferir as lacunas acima contra o banco real e corrigir a migração
   base se houver divergência.
5. Só considerar o backend reproduzível quando o rebuild limpo passar
   nesses testes. Repetir a validação a cada migração nova relevante.

## Edge Functions

Código em `supabase/functions/`. Deploy é manual (dashboard ou CLI do
Supabase) e deve ser registrado com data e versão. Alterações em função sem
deploy correspondente **não** estão em produção — conferir antes de declarar
uma correção entregue. Em especial, a quota do assistente
(`swiri-assistant`) exige a migração
`20261220180100_swiri_assistant_quota.sql` aplicada **antes** do deploy da
função atualizada.
