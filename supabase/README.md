# Backend SWIRI (Supabase)

## Estado atual

As migrações em `supabase/migrations/` são **aditivas**: criam tabelas
satélites (evidências, correlação, UEBA, contador, quota do assistente) e
correções pontuais. As tabelas centrais (`swiri_workspaces`,
`swiri_workspace_members`, `swiri_telemetry_events`, `swiri_detections`,
`swiri_detection_rules`, `swiri_incidents`, `swiri_integrations`,
`swiri_assets`, `swiri_playbooks`, `swiri_qa_runs`, `swiri_audit_events`
etc.), suas policies RLS e funções como `private.swiri_has_access()` e
`swiri_ingest_consume_quota` **ainda não estão versionadas** — foram criadas
direto no banco. Sem isso, o backend não é reproduzível a partir do
repositório (achado S-01 da auditoria de 20/12/2026).

## Como o schema base será versionado

1. Executar o script de exportação somente leitura
   (`exportar-schema-swiri.sql`, entregue fora do repositório) no SQL Editor
   do projeto Supabase e exportar os 6 resultados como CSV.
2. A partir dos CSVs, gerar `supabase/migrations/00000000000000_swiri_base_schema.sql`
   com tabelas, constraints, índices, RLS, policies, funções e grants na
   ordem de dependência, de forma idempotente (`if not exists` /
   `create or replace` / `drop policy if exists` antes de criar).
3. Revisar o arquivo gerado em busca de qualquer segredo embutido antes de
   commitar. Nenhum dado de usuário entra na migração.

## Como validar o rebuild

1. Criar um projeto Supabase descartável (ou banco local com as extensões
   `pgcrypto` e o schema `auth` simulado).
2. Aplicar as migrações em ordem cronológica, começando pela base.
3. Rodar os testes de isolamento: dois usuários em workspaces diferentes
   não podem ler/escrever dados um do outro (teste negativo de RLS), e as
   Edge Functions devem responder `health` sem erro.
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
