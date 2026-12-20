-- =====================================================================
-- SWIRI — SCHEMA BASE (migração de rebuild)
-- =====================================================================
-- Origem: exportação de metadados do banco real em 20/12/2026
-- (consultas 1 a 6: tabelas/RLS, colunas, constraints, policies,
-- funções e grants de tabela; consultas complementares 7a a 7d:
-- grants de EXECUTE das funções, triggers, índices e identity),
-- enviada pelo mantenedor. Gerada para tornar o backend reproduzível
-- a partir do repositório (achado S-01).
--
-- ATENÇÃO: NÃO executar no banco atual/produção — os objetos já existem
-- lá. Esta migração é para rebuild em projeto Supabase limpo/descartável,
-- aplicada ANTES das demais migrações (prefixo 00000000000000 ordena
-- primeiro). Como as migrações posteriores são aditivas/idempotentes em
-- sua maioria, validar o rebuild completo em ambiente descartável antes
-- de confiar nela (ver supabase/README.md).
--
-- Projeto compartilhado: a exportação revelou objetos de outro produto
-- no mesmo projeto Supabase (ex.: private.pv_is_conversation_member,
-- tabelas pv_*). Eles NÃO foram incluídos aqui. Recomendação registrada
-- na auditoria: projeto Supabase dedicado ao SWIRI.
--
-- VERIFICAÇÕES COMPLEMENTARES (7a a 7d, 20/12/2026) — lacunas da
-- primeira exportação resolvidas contra o banco real:
--  * Triggers: 13 triggers reais exportados (14 linhas; o de
--    append-only cobre update+delete), com nomes/momentos/eventos
--    exatos, criados ao final desta migração.
--  * Índices: todos os índices exportados; os não-constraint (61,
--    incluindo únicos nomeados e parciais) são criados após as
--    tabelas, antes das constraints (as FKs compostas dependem dos
--    únicos (workspace_id, id) de assets/telemetry).
--  * Identity: swiri_audit_events.id é GENERATED ALWAYS AS IDENTITY.
--  * Grants de EXECUTE: confirmados — UEBA, quota de ingestão,
--    contador público e rate limit só service_role; quota do
--    assistente e helpers de acesso authenticated+service_role;
--    funções de trigger sem grant (só postgres, exceto
--    swiri_prevent_workspace_owner_change, também service_role).
-- LACUNA RESTANTE:
--  * Extensões: usa-se extensions.digest (pgcrypto no schema
--    extensions, padrão Supabase) e gen_random_uuid(); garantir
--    pgcrypto instalado em rebuild fora do Supabase.
--  * A linha única do contador público (id=1) é inferida da RPC que
--    a lê/atualiza; mantida ao final.
-- =====================================================================

create schema if not exists private;
create extension if not exists pgcrypto with schema extensions;

-- ---------------------------------------------------------------------
-- Tabelas (27), em ordem de dependência de FK
-- ---------------------------------------------------------------------

create table if not exists public.swiri_workspaces (
  id uuid not null default gen_random_uuid(),
  name text not null,
  owner_id uuid not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.swiri_workspace_members (
  id uuid not null default gen_random_uuid(),
  workspace_id uuid not null,
  user_id uuid not null,
  role text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.swiri_telemetry_events (
  id uuid not null default gen_random_uuid(),
  workspace_id uuid not null,
  source text not null,
  event_type text not null,
  severity text not null default 'low'::text,
  payload jsonb not null default '{}'::jsonb,
  observed_at timestamptz not null default now(),
  ingested_by uuid,
  created_at timestamptz not null default now(),
  external_event_id text
);

create table if not exists public.swiri_assets (
  id uuid not null default gen_random_uuid(),
  workspace_id uuid not null,
  asset_key text not null,
  name text not null,
  asset_type text not null default 'unknown'::text,
  environment text not null default 'production'::text,
  criticality text not null default 'medium'::text,
  internet_exposed boolean not null default false,
  owner_ref text,
  last_seen_at timestamptz,
  metadata jsonb not null default '{}'::jsonb,
  created_by uuid not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.swiri_asset_dependencies (
  id uuid not null default gen_random_uuid(),
  workspace_id uuid not null,
  source_asset_id uuid not null,
  target_asset_id uuid not null,
  dependency_type text not null default 'depends_on'::text,
  criticality_weight numeric not null default 1,
  confidence numeric not null default 0.5,
  evidence_source text not null default 'operator_declared'::text,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create table if not exists public.swiri_integrations (
  id uuid not null default gen_random_uuid(),
  workspace_id uuid not null,
  provider text not null,
  display_name text not null,
  status text not null default 'pending'::text,
  ingest_mode text not null default 'webhook'::text,
  credential_secret_ref text,
  config jsonb not null default '{}'::jsonb,
  scopes text[] not null default ARRAY[]::text[],
  last_seen_at timestamptz,
  last_error_code text,
  last_error_at timestamptz,
  created_by uuid not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.swiri_integration_credentials (
  id uuid not null default gen_random_uuid(),
  workspace_id uuid not null,
  integration_id uuid not null,
  token_hash text not null,
  token_prefix text not null,
  created_by uuid not null,
  created_at timestamptz not null default now(),
  last_used_at timestamptz,
  revoked_at timestamptz,
  request_window_started_at timestamptz not null default now(),
  request_count integer not null default 0
);

create table if not exists public.swiri_detection_rules (
  id uuid not null default gen_random_uuid(),
  workspace_id uuid not null,
  rule_key text not null,
  name text not null,
  description text not null default ''::text,
  event_type text not null,
  source_pattern text,
  match_conditions jsonb not null default '{}'::jsonb,
  severity text not null default 'medium'::text,
  base_score integer not null default 50,
  enabled boolean not null default false,
  version integer not null default 1,
  created_by uuid not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.swiri_incidents (
  id uuid not null default gen_random_uuid(),
  workspace_id uuid not null,
  created_by uuid not null,
  external_ref text,
  title text not null,
  description text not null default ''::text,
  source text not null default 'manual'::text,
  severity text not null default 'medium'::text,
  status text not null default 'open'::text,
  confidence numeric,
  metadata jsonb not null default '{}'::jsonb,
  detected_at timestamptz not null default now(),
  resolved_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.swiri_detections (
  id uuid not null default gen_random_uuid(),
  workspace_id uuid not null,
  telemetry_event_id uuid,
  rule_id uuid,
  fingerprint text not null,
  title text not null,
  severity text not null,
  confidence numeric not null default 0.5,
  risk_score integer not null,
  status text not null default 'new'::text,
  evidence jsonb not null default '{}'::jsonb,
  incident_id uuid,
  first_seen_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  occurrence_count integer not null default 1,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.swiri_actions (
  id uuid not null default gen_random_uuid(),
  workspace_id uuid not null,
  incident_id uuid not null,
  proposed_by uuid not null,
  reviewed_by uuid,
  title text not null,
  rationale text not null default ''::text,
  action_type text not null default 'manual_review'::text,
  risk text not null default 'medium'::text,
  reversible boolean not null default true,
  confidence numeric not null default 0.5,
  status text not null default 'proposed'::text,
  execution_mode text not null default 'manual_only'::text,
  payload jsonb not null default '{}'::jsonb,
  review_note text,
  reviewed_at timestamptz,
  executed_at timestamptz,
  idempotency_key text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.swiri_playbooks (
  id uuid not null default gen_random_uuid(),
  workspace_id uuid not null,
  playbook_key text not null,
  name text not null,
  description text not null default ''::text,
  category text not null default 'investigation'::text,
  risk_level text not null default 'medium'::text,
  definition jsonb not null default '[]'::jsonb,
  version integer not null default 1,
  requires_approval boolean not null default true,
  enabled boolean not null default false,
  created_by uuid not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.swiri_playbook_runs (
  id uuid not null default gen_random_uuid(),
  workspace_id uuid not null,
  playbook_id uuid not null,
  incident_id uuid,
  proposed_by uuid not null,
  approved_by uuid,
  status text not null default 'proposed'::text,
  execution_mode text not null default 'manual_only'::text,
  step_snapshot jsonb not null default '[]'::jsonb,
  result jsonb not null default '{}'::jsonb,
  approval_note text,
  idempotency_key text,
  proposed_at timestamptz not null default now(),
  decided_at timestamptz,
  started_at timestamptz,
  completed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.swiri_qa_runs (
  id uuid not null default gen_random_uuid(),
  workspace_id uuid not null,
  suite text not null,
  status text not null default 'queued'::text,
  initiated_by uuid,
  checks_total integer not null default 0,
  checks_passed integer not null default 0,
  checks_failed integer not null default 0,
  checks_blocked integer not null default 0,
  findings jsonb not null default '[]'::jsonb,
  environment jsonb not null default '{}'::jsonb,
  started_at timestamptz not null default now(),
  completed_at timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists public.swiri_audit_events (
  id bigint generated always as identity not null,
  workspace_id uuid not null,
  actor_id uuid,
  actor_type text not null default 'user'::text,
  entity_type text not null,
  entity_id text,
  event_type text not null,
  details jsonb not null default '{}'::jsonb,
  previous_hash text,
  event_hash text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.swiri_evidence_records (
  id uuid not null default gen_random_uuid(),
  workspace_id uuid not null,
  telemetry_event_id uuid,
  detection_id uuid,
  evidence_type text not null default 'event_snapshot'::text,
  source text not null,
  title text not null,
  content jsonb not null default '{}'::jsonb,
  content_sha256 text not null,
  captured_at timestamptz not null default now(),
  captured_by uuid not null,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create table if not exists public.swiri_correction_proposals (
  id uuid not null default gen_random_uuid(),
  workspace_id uuid not null,
  incident_id uuid,
  detection_id uuid,
  title text not null,
  rationale text not null,
  proposed_diff jsonb not null default '{}'::jsonb,
  risk_level text not null default 'medium'::text,
  status text not null default 'draft'::text,
  created_by uuid not null,
  reviewed_by uuid,
  review_note text,
  before_sha256 text,
  after_sha256 text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  reviewed_at timestamptz
);

create table if not exists public.swiri_correlation_cases (
  id uuid not null default gen_random_uuid(),
  workspace_id uuid not null,
  fingerprint text not null,
  title text not null,
  summary text not null,
  status text not null default 'candidate'::text,
  correlation_strength text not null,
  signal_count integer not null,
  source_count integer not null,
  event_type_count integer not null,
  entity_type text not null,
  entity_fingerprint text not null,
  first_seen_at timestamptz not null,
  last_seen_at timestamptz not null,
  correlation_version text not null default '3.9.2'::text,
  created_by uuid not null default auth.uid(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.swiri_correlation_evidence (
  id uuid not null default gen_random_uuid(),
  workspace_id uuid not null,
  case_id uuid not null,
  telemetry_event_id uuid not null,
  source text not null,
  event_type text not null,
  observed_at timestamptz not null,
  snapshot jsonb not null default '{}'::jsonb,
  content_sha256 text not null,
  captured_by uuid not null default auth.uid(),
  captured_at timestamptz not null default now()
);

create table if not exists public.swiri_behavior_profiles (
  id uuid not null default gen_random_uuid(),
  workspace_id uuid not null,
  actor_key text not null,
  source_key text not null default '*'::text,
  event_type text not null default '*'::text,
  sample_count bigint not null default 0,
  mean_interval_seconds double precision,
  m2_interval_seconds double precision not null default 0,
  median_events_per_10m double precision,
  mad_events_per_10m double precision,
  last_observed_at timestamptz,
  baseline_status text not null default 'warming'::text,
  updated_at timestamptz not null default now(),
  active_days integer not null default 0,
  observation_span_seconds bigint not null default 0,
  baseline_version text not null default 'ueba-lite-1'::text,
  actor_type text not null default 'unknown'::text,
  maturity_status text not null default 'warming'::text,
  active_10m_buckets integer not null default 0,
  maturity_policy jsonb not null default '{"window_days": 14, "minimum_samples": 100, "minimum_span_days": 7, "minimum_active_days": 5, "minimum_active_10m_buckets": 30}'::jsonb,
  maturity_evaluated_at timestamptz,
  mature_since timestamptz
);

create table if not exists public.swiri_behavior_profile_history (
  id uuid not null default gen_random_uuid(),
  workspace_id uuid not null,
  actor_key text not null,
  source_key text not null,
  event_type text not null,
  actor_type text not null,
  baseline_version text not null,
  baseline_status text not null,
  maturity_status text not null,
  sample_count bigint not null,
  active_days integer not null,
  observation_span_seconds bigint not null,
  active_10m_buckets integer not null,
  median_events_per_10m double precision,
  mad_events_per_10m double precision,
  policy jsonb not null default '{}'::jsonb,
  captured_at timestamptz not null default now()
);

create table if not exists public.swiri_behavior_observations (
  id uuid not null default gen_random_uuid(),
  workspace_id uuid not null,
  telemetry_event_id uuid not null,
  actor_key text not null,
  feature_vector jsonb not null default '{}'::jsonb,
  anomaly_score integer not null default 0,
  reasons jsonb not null default '[]'::jsonb,
  observed_at timestamptz not null,
  created_at timestamptz not null default now()
);

create table if not exists public.swiri_collector_sync_receipts (
  id uuid not null default gen_random_uuid(),
  workspace_id uuid not null,
  collector_id text not null,
  external_event_id text not null,
  payload_sha256 text not null,
  received_at timestamptz not null default now(),
  status text not null default 'accepted'::text,
  metadata jsonb not null default '{}'::jsonb
);

create table if not exists public.swiri_assistant_usage (
  id uuid not null default gen_random_uuid(),
  workspace_id uuid not null,
  user_id uuid not null,
  created_at timestamptz not null default now()
);

create table if not exists public.swiri_public_access_counter (
  id smallint not null,
  total bigint not null default 0,
  updated_at timestamptz not null default now()
);

create table if not exists public.swiri_public_access_visitors (
  visitor_id uuid not null,
  last_counted_at timestamptz not null
);

create table if not exists public.swiri_public_rate_limits (
  ip_hash text not null,
  window_started_at timestamptz not null default now(),
  request_count integer not null default 0,
  updated_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- Índices não-constraint (61, conforme exportação 7c; índices de
-- PK/unique-constraint nascem com as constraints, abaixo). Criados
-- antes das constraints porque as FKs compostas referenciam os
-- únicos (workspace_id, id) de swiri_assets/swiri_telemetry_events.
-- ---------------------------------------------------------------------
create index if not exists swiri_actions_incident_id_idx on public.swiri_actions using btree (incident_id);
create index if not exists swiri_actions_proposed_by_idx on public.swiri_actions using btree (proposed_by);
create index if not exists swiri_actions_reviewed_by_idx on public.swiri_actions using btree (reviewed_by);
create index if not exists swiri_actions_workspace_status_idx on public.swiri_actions using btree (workspace_id, status, created_at desc);
create index if not exists swiri_asset_dependencies_source_fk_idx on public.swiri_asset_dependencies using btree (source_asset_id);
create index if not exists swiri_asset_dependencies_target_idx on public.swiri_asset_dependencies using btree (target_asset_id);
create index if not exists swiri_asset_deps_source on public.swiri_asset_dependencies using btree (workspace_id, source_asset_id);
create index if not exists swiri_asset_deps_target on public.swiri_asset_dependencies using btree (workspace_id, target_asset_id);
create index if not exists swiri_assets_created_by_idx on public.swiri_assets using btree (created_by);
create index if not exists swiri_assets_workspace_criticality_idx on public.swiri_assets using btree (workspace_id, criticality, internet_exposed);
create unique index if not exists swiri_assets_workspace_id_id_uq on public.swiri_assets using btree (workspace_id, id);
create index if not exists swiri_assistant_usage_user_time_idx on public.swiri_assistant_usage using btree (user_id, created_at desc);
create index if not exists swiri_assistant_usage_workspace_time_idx on public.swiri_assistant_usage using btree (workspace_id, created_at desc);
create index if not exists swiri_audit_events_actor_id_idx on public.swiri_audit_events using btree (actor_id);
create index if not exists swiri_audit_workspace_created_idx on public.swiri_audit_events using btree (workspace_id, created_at desc);
create index if not exists swiri_behavior_obs_workspace_time on public.swiri_behavior_observations using btree (workspace_id, observed_at desc);
create index if not exists swiri_behavior_observations_event_idx on public.swiri_behavior_observations using btree (telemetry_event_id);
create index if not exists swiri_behavior_profile_history_workspace_idx on public.swiri_behavior_profile_history using btree (workspace_id, captured_at desc);
create index if not exists swiri_collector_receipts_workspace_time_idx on public.swiri_collector_sync_receipts using btree (workspace_id, received_at desc);
create index if not exists swiri_correction_proposals_created_by_idx on public.swiri_correction_proposals using btree (created_by);
create index if not exists swiri_correction_proposals_detection_id_idx on public.swiri_correction_proposals using btree (detection_id) where (detection_id is not null);
create index if not exists swiri_correction_proposals_incident_id_idx on public.swiri_correction_proposals using btree (incident_id) where (incident_id is not null);
create index if not exists swiri_correction_proposals_reviewed_by_idx on public.swiri_correction_proposals using btree (reviewed_by) where (reviewed_by is not null);
create index if not exists swiri_correction_workspace_status_idx on public.swiri_correction_proposals using btree (workspace_id, status, created_at desc);
create index if not exists swiri_corr_cases_workspace_recent_idx on public.swiri_correlation_cases using btree (workspace_id, last_seen_at desc);
create index if not exists swiri_corr_evidence_case_idx on public.swiri_correlation_evidence using btree (workspace_id, case_id, observed_at desc);
create index if not exists swiri_detection_rules_created_by_idx on public.swiri_detection_rules using btree (created_by);
create index if not exists swiri_rules_workspace_enabled_idx on public.swiri_detection_rules using btree (workspace_id, enabled, event_type);
create index if not exists swiri_detections_incident_id_idx on public.swiri_detections using btree (incident_id);
create index if not exists swiri_detections_rule_id_idx on public.swiri_detections using btree (rule_id);
create index if not exists swiri_detections_telemetry_idx on public.swiri_detections using btree (telemetry_event_id);
create index if not exists swiri_detections_workspace_status_idx on public.swiri_detections using btree (workspace_id, status, severity, last_seen_at desc);
create index if not exists swiri_evidence_event_idx on public.swiri_evidence_records using btree (telemetry_event_id) where (telemetry_event_id is not null);
create index if not exists swiri_evidence_records_captured_by_idx on public.swiri_evidence_records using btree (captured_by) where (captured_by is not null);
create index if not exists swiri_evidence_records_detection_id_idx on public.swiri_evidence_records using btree (detection_id) where (detection_id is not null);
create index if not exists swiri_evidence_workspace_time_idx on public.swiri_evidence_records using btree (workspace_id, captured_at desc);
create index if not exists swiri_incidents_created_by_idx on public.swiri_incidents using btree (created_by);
create index if not exists swiri_incidents_workspace_severity_idx on public.swiri_incidents using btree (workspace_id, severity, detected_at desc);
create index if not exists swiri_incidents_workspace_status_idx on public.swiri_incidents using btree (workspace_id, status, detected_at desc);
create index if not exists swiri_integration_credentials_created_by_idx on public.swiri_integration_credentials using btree (created_by);
create index if not exists swiri_integration_credentials_integration_id_idx on public.swiri_integration_credentials using btree (integration_id);
create index if not exists swiri_integration_credentials_workspace_idx on public.swiri_integration_credentials using btree (workspace_id, integration_id, revoked_at);
create index if not exists swiri_integrations_created_by_idx on public.swiri_integrations using btree (created_by);
create index if not exists swiri_integrations_workspace_status_idx on public.swiri_integrations using btree (workspace_id, status);
create index if not exists swiri_playbook_runs_approved_by_idx on public.swiri_playbook_runs using btree (approved_by);
create index if not exists swiri_playbook_runs_incident_id_idx on public.swiri_playbook_runs using btree (incident_id);
create index if not exists swiri_playbook_runs_playbook_id_idx on public.swiri_playbook_runs using btree (playbook_id);
create index if not exists swiri_playbook_runs_proposed_by_idx on public.swiri_playbook_runs using btree (proposed_by);
create unique index if not exists swiri_playbook_runs_workspace_idempotency_uidx on public.swiri_playbook_runs using btree (workspace_id, idempotency_key) where (idempotency_key is not null);
create index if not exists swiri_playbook_runs_workspace_status_idx on public.swiri_playbook_runs using btree (workspace_id, status, proposed_at desc);
create index if not exists swiri_playbooks_created_by_idx on public.swiri_playbooks using btree (created_by);
create index if not exists swiri_playbooks_workspace_enabled_idx on public.swiri_playbooks using btree (workspace_id, enabled, category);
create index if not exists swiri_qa_runs_initiated_by_idx on public.swiri_qa_runs using btree (initiated_by);
create index if not exists swiri_qa_runs_workspace_started_idx on public.swiri_qa_runs using btree (workspace_id, started_at desc);
create index if not exists swiri_telemetry_events_ingested_by_idx on public.swiri_telemetry_events using btree (ingested_by);
create unique index if not exists swiri_telemetry_external_id_uq on public.swiri_telemetry_events using btree (workspace_id, source, external_event_id);
create index if not exists swiri_telemetry_ueba_lookup_idx on public.swiri_telemetry_events using btree (workspace_id, source, event_type, observed_at desc);
create unique index if not exists swiri_telemetry_workspace_id_id_uq on public.swiri_telemetry_events using btree (workspace_id, id);
create index if not exists swiri_telemetry_workspace_observed_idx on public.swiri_telemetry_events using btree (workspace_id, observed_at desc);
create index if not exists swiri_workspace_members_user_id_idx on public.swiri_workspace_members using btree (user_id);
create index if not exists swiri_workspaces_owner_id_idx on public.swiri_workspaces using btree (owner_id);

-- ---------------------------------------------------------------------
-- Constraints (nomes e definições conforme exportação)
-- ---------------------------------------------------------------------
-- Aplicadas via bloco idempotente: ignora se já existir.
do $$
declare r record;
begin
  for r in select * from (values
    ('swiri_workspaces','swiri_workspaces_pkey','PRIMARY KEY (id)'),
    ('swiri_workspaces','swiri_workspaces_name_check','CHECK (((length(TRIM(BOTH FROM name)) >= 2) AND (length(TRIM(BOTH FROM name)) <= 120)))'),
    ('swiri_workspaces','swiri_workspaces_owner_id_fkey','FOREIGN KEY (owner_id) REFERENCES auth.users(id) ON DELETE RESTRICT'),
    ('swiri_workspace_members','swiri_workspace_members_pkey','PRIMARY KEY (id)'),
    ('swiri_workspace_members','swiri_workspace_members_role_check','CHECK ((role = ANY (ARRAY[''owner''::text, ''admin''::text, ''analyst''::text, ''viewer''::text])))'),
    ('swiri_workspace_members','swiri_workspace_members_user_id_fkey','FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE RESTRICT'),
    ('swiri_workspace_members','swiri_workspace_members_workspace_id_fkey','FOREIGN KEY (workspace_id) REFERENCES swiri_workspaces(id) ON DELETE CASCADE'),
    ('swiri_workspace_members','swiri_workspace_members_workspace_id_user_id_key','UNIQUE (workspace_id, user_id)'),
    ('swiri_telemetry_events','swiri_telemetry_events_pkey','PRIMARY KEY (id)'),
    ('swiri_telemetry_events','swiri_telemetry_events_severity_check','CHECK ((severity = ANY (ARRAY[''low''::text, ''medium''::text, ''high''::text, ''critical''::text])))'),
    ('swiri_telemetry_events','swiri_telemetry_events_workspace_id_fkey','FOREIGN KEY (workspace_id) REFERENCES swiri_workspaces(id) ON DELETE CASCADE'),
    ('swiri_telemetry_events','swiri_telemetry_events_ingested_by_fkey','FOREIGN KEY (ingested_by) REFERENCES auth.users(id) ON DELETE SET NULL'),
    ('swiri_assets','swiri_assets_pkey','PRIMARY KEY (id)'),
    ('swiri_assets','swiri_assets_criticality_check','CHECK ((criticality = ANY (ARRAY[''low''::text, ''medium''::text, ''high''::text, ''critical''::text])))'),
    ('swiri_assets','swiri_assets_workspace_id_asset_key_key','UNIQUE (workspace_id, asset_key)'),
    ('swiri_assets','swiri_assets_workspace_id_fkey','FOREIGN KEY (workspace_id) REFERENCES swiri_workspaces(id) ON DELETE CASCADE'),
    ('swiri_assets','swiri_assets_created_by_fkey','FOREIGN KEY (created_by) REFERENCES auth.users(id)'),
    ('swiri_asset_dependencies','swiri_asset_dependencies_pkey','PRIMARY KEY (id)'),
    ('swiri_asset_dependencies','swiri_asset_dependencies_check','CHECK ((source_asset_id <> target_asset_id))'),
    ('swiri_asset_dependencies','swiri_asset_dependencies_confidence_check','CHECK (((confidence >= (0)::numeric) AND (confidence <= (1)::numeric)))'),
    ('swiri_asset_dependencies','swiri_asset_dependencies_criticality_weight_check','CHECK (((criticality_weight >= (0)::numeric) AND (criticality_weight <= (5)::numeric)))'),
    ('swiri_asset_dependencies','swiri_asset_dependencies_source_asset_id_fkey','FOREIGN KEY (source_asset_id) REFERENCES swiri_assets(id) ON DELETE CASCADE'),
    ('swiri_asset_dependencies','swiri_asset_dependencies_target_asset_id_fkey','FOREIGN KEY (target_asset_id) REFERENCES swiri_assets(id) ON DELETE CASCADE'),
    ('swiri_asset_dependencies','swiri_asset_dependencies_workspace_id_fkey','FOREIGN KEY (workspace_id) REFERENCES swiri_workspaces(id) ON DELETE CASCADE'),
    ('swiri_asset_dependencies','swiri_asset_dependencies_workspace_id_source_asset_id_targe_key','UNIQUE (workspace_id, source_asset_id, target_asset_id, dependency_type)'),
    ('swiri_asset_dependencies','swiri_asset_deps_source_workspace_fk','FOREIGN KEY (workspace_id, source_asset_id) REFERENCES swiri_assets(workspace_id, id) ON DELETE CASCADE'),
    ('swiri_asset_dependencies','swiri_asset_deps_target_workspace_fk','FOREIGN KEY (workspace_id, target_asset_id) REFERENCES swiri_assets(workspace_id, id) ON DELETE CASCADE'),
    ('swiri_integrations','swiri_integrations_pkey','PRIMARY KEY (id)'),
    ('swiri_integrations','swiri_integrations_ingest_mode_check','CHECK ((ingest_mode = ANY (ARRAY[''webhook''::text, ''polling''::text, ''agent''::text, ''manual''::text])))'),
    ('swiri_integrations','swiri_integrations_status_check','CHECK ((status = ANY (ARRAY[''pending''::text, ''active''::text, ''degraded''::text, ''disabled''::text, ''error''::text])))'),
    ('swiri_integrations','swiri_integrations_workspace_id_fkey','FOREIGN KEY (workspace_id) REFERENCES swiri_workspaces(id) ON DELETE CASCADE'),
    ('swiri_integrations','swiri_integrations_created_by_fkey','FOREIGN KEY (created_by) REFERENCES auth.users(id)'),
    ('swiri_integrations','swiri_integrations_workspace_id_provider_display_name_key','UNIQUE (workspace_id, provider, display_name)'),
    ('swiri_integration_credentials','swiri_integration_credentials_pkey','PRIMARY KEY (id)'),
    ('swiri_integration_credentials','swiri_integration_credentials_request_count_check','CHECK ((request_count >= 0))'),
    ('swiri_integration_credentials','swiri_integration_credentials_token_hash_key','UNIQUE (token_hash)'),
    ('swiri_integration_credentials','swiri_integration_credentials_workspace_id_fkey','FOREIGN KEY (workspace_id) REFERENCES swiri_workspaces(id) ON DELETE CASCADE'),
    ('swiri_integration_credentials','swiri_integration_credentials_integration_id_fkey','FOREIGN KEY (integration_id) REFERENCES swiri_integrations(id) ON DELETE CASCADE'),
    ('swiri_integration_credentials','swiri_integration_credentials_created_by_fkey','FOREIGN KEY (created_by) REFERENCES auth.users(id)'),
    ('swiri_detection_rules','swiri_detection_rules_pkey','PRIMARY KEY (id)'),
    ('swiri_detection_rules','swiri_detection_rules_base_score_check','CHECK (((base_score >= 0) AND (base_score <= 100)))'),
    ('swiri_detection_rules','swiri_detection_rules_severity_check','CHECK ((severity = ANY (ARRAY[''low''::text, ''medium''::text, ''high''::text, ''critical''::text])))'),
    ('swiri_detection_rules','swiri_detection_rules_version_check','CHECK ((version > 0))'),
    ('swiri_detection_rules','swiri_detection_rules_workspace_id_fkey','FOREIGN KEY (workspace_id) REFERENCES swiri_workspaces(id) ON DELETE CASCADE'),
    ('swiri_detection_rules','swiri_detection_rules_created_by_fkey','FOREIGN KEY (created_by) REFERENCES auth.users(id)'),
    ('swiri_detection_rules','swiri_detection_rules_workspace_id_rule_key_key','UNIQUE (workspace_id, rule_key)'),
    ('swiri_incidents','swiri_incidents_pkey','PRIMARY KEY (id)'),
    ('swiri_incidents','swiri_incidents_confidence_check','CHECK (((confidence IS NULL) OR ((confidence >= (0)::numeric) AND (confidence <= (1)::numeric))))'),
    ('swiri_incidents','swiri_incidents_severity_check','CHECK ((severity = ANY (ARRAY[''low''::text, ''medium''::text, ''high''::text, ''critical''::text])))'),
    ('swiri_incidents','swiri_incidents_status_check','CHECK ((status = ANY (ARRAY[''open''::text, ''triage''::text, ''contained''::text, ''resolved''::text, ''closed''::text])))'),
    ('swiri_incidents','swiri_incidents_title_check','CHECK (((length(TRIM(BOTH FROM title)) >= 3) AND (length(TRIM(BOTH FROM title)) <= 240)))'),
    ('swiri_incidents','swiri_incidents_workspace_id_fkey','FOREIGN KEY (workspace_id) REFERENCES swiri_workspaces(id) ON DELETE CASCADE'),
    ('swiri_incidents','swiri_incidents_created_by_fkey','FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE RESTRICT'),
    ('swiri_detections','swiri_detections_pkey','PRIMARY KEY (id)'),
    ('swiri_detections','swiri_detections_confidence_check','CHECK (((confidence >= (0)::numeric) AND (confidence <= (1)::numeric)))'),
    ('swiri_detections','swiri_detections_occurrence_count_check','CHECK ((occurrence_count > 0))'),
    ('swiri_detections','swiri_detections_risk_score_check','CHECK (((risk_score >= 0) AND (risk_score <= 100)))'),
    ('swiri_detections','swiri_detections_severity_check','CHECK ((severity = ANY (ARRAY[''low''::text, ''medium''::text, ''high''::text, ''critical''::text])))'),
    ('swiri_detections','swiri_detections_status_check','CHECK ((status = ANY (ARRAY[''new''::text, ''triaged''::text, ''promoted''::text, ''dismissed''::text, ''resolved''::text])))'),
    ('swiri_detections','swiri_detections_workspace_id_fingerprint_key','UNIQUE (workspace_id, fingerprint)'),
    ('swiri_detections','swiri_detections_workspace_id_fkey','FOREIGN KEY (workspace_id) REFERENCES swiri_workspaces(id) ON DELETE CASCADE'),
    ('swiri_detections','swiri_detections_telemetry_event_id_fkey','FOREIGN KEY (telemetry_event_id) REFERENCES swiri_telemetry_events(id) ON DELETE SET NULL'),
    ('swiri_detections','swiri_detections_rule_id_fkey','FOREIGN KEY (rule_id) REFERENCES swiri_detection_rules(id) ON DELETE SET NULL'),
    ('swiri_detections','swiri_detections_incident_id_fkey','FOREIGN KEY (incident_id) REFERENCES swiri_incidents(id) ON DELETE SET NULL'),
    ('swiri_actions','swiri_actions_pkey','PRIMARY KEY (id)'),
    ('swiri_actions','swiri_actions_confidence_check','CHECK (((confidence >= (0)::numeric) AND (confidence <= (1)::numeric)))'),
    ('swiri_actions','swiri_actions_execution_mode_check','CHECK ((execution_mode = ANY (ARRAY[''manual_only''::text, ''approved_adapter''::text])))'),
    ('swiri_actions','swiri_actions_risk_check','CHECK ((risk = ANY (ARRAY[''low''::text, ''medium''::text, ''high''::text, ''critical''::text])))'),
    ('swiri_actions','swiri_actions_status_check','CHECK ((status = ANY (ARRAY[''proposed''::text, ''approved''::text, ''rejected''::text, ''queued''::text, ''executing''::text, ''succeeded''::text, ''failed''::text, ''cancelled''::text])))'),
    ('swiri_actions','swiri_actions_title_check','CHECK (((length(TRIM(BOTH FROM title)) >= 3) AND (length(TRIM(BOTH FROM title)) <= 240)))'),
    ('swiri_actions','swiri_actions_workspace_id_idempotency_key_key','UNIQUE (workspace_id, idempotency_key)'),
    ('swiri_actions','swiri_actions_workspace_id_fkey','FOREIGN KEY (workspace_id) REFERENCES swiri_workspaces(id) ON DELETE CASCADE'),
    ('swiri_actions','swiri_actions_incident_id_fkey','FOREIGN KEY (incident_id) REFERENCES swiri_incidents(id) ON DELETE CASCADE'),
    ('swiri_actions','swiri_actions_proposed_by_fkey','FOREIGN KEY (proposed_by) REFERENCES auth.users(id) ON DELETE RESTRICT'),
    ('swiri_actions','swiri_actions_reviewed_by_fkey','FOREIGN KEY (reviewed_by) REFERENCES auth.users(id) ON DELETE RESTRICT'),
    ('swiri_playbooks','swiri_playbooks_pkey','PRIMARY KEY (id)'),
    ('swiri_playbooks','swiri_playbooks_risk_level_check','CHECK ((risk_level = ANY (ARRAY[''low''::text, ''medium''::text, ''high''::text, ''critical''::text])))'),
    ('swiri_playbooks','swiri_playbooks_version_check','CHECK ((version > 0))'),
    ('swiri_playbooks','swiri_playbooks_workspace_id_playbook_key_key','UNIQUE (workspace_id, playbook_key)'),
    ('swiri_playbooks','swiri_playbooks_workspace_id_fkey','FOREIGN KEY (workspace_id) REFERENCES swiri_workspaces(id) ON DELETE CASCADE'),
    ('swiri_playbooks','swiri_playbooks_created_by_fkey','FOREIGN KEY (created_by) REFERENCES auth.users(id)'),
    ('swiri_playbook_runs','swiri_playbook_runs_pkey','PRIMARY KEY (id)'),
    ('swiri_playbook_runs','swiri_playbook_runs_execution_mode_check','CHECK ((execution_mode = ANY (ARRAY[''manual_only''::text, ''simulation''::text, ''connector''::text])))'),
    ('swiri_playbook_runs','swiri_playbook_runs_status_check','CHECK ((status = ANY (ARRAY[''proposed''::text, ''approved''::text, ''rejected''::text, ''running''::text, ''completed''::text, ''failed''::text, ''cancelled''::text])))'),
    ('swiri_playbook_runs','swiri_playbook_runs_workspace_id_idempotency_key_key','UNIQUE (workspace_id, idempotency_key)'),
    ('swiri_playbook_runs','swiri_playbook_runs_workspace_id_fkey','FOREIGN KEY (workspace_id) REFERENCES swiri_workspaces(id) ON DELETE CASCADE'),
    ('swiri_playbook_runs','swiri_playbook_runs_playbook_id_fkey','FOREIGN KEY (playbook_id) REFERENCES swiri_playbooks(id) ON DELETE RESTRICT'),
    ('swiri_playbook_runs','swiri_playbook_runs_incident_id_fkey','FOREIGN KEY (incident_id) REFERENCES swiri_incidents(id) ON DELETE SET NULL'),
    ('swiri_playbook_runs','swiri_playbook_runs_proposed_by_fkey','FOREIGN KEY (proposed_by) REFERENCES auth.users(id)'),
    ('swiri_playbook_runs','swiri_playbook_runs_approved_by_fkey','FOREIGN KEY (approved_by) REFERENCES auth.users(id)'),
    ('swiri_qa_runs','swiri_qa_runs_pkey','PRIMARY KEY (id)'),
    ('swiri_qa_runs','swiri_qa_runs_checks_blocked_check','CHECK ((checks_blocked >= 0))'),
    ('swiri_qa_runs','swiri_qa_runs_checks_failed_check','CHECK ((checks_failed >= 0))'),
    ('swiri_qa_runs','swiri_qa_runs_checks_passed_check','CHECK ((checks_passed >= 0))'),
    ('swiri_qa_runs','swiri_qa_runs_checks_total_check','CHECK ((checks_total >= 0))'),
    ('swiri_qa_runs','swiri_qa_runs_status_check','CHECK ((status = ANY (ARRAY[''queued''::text, ''running''::text, ''passed''::text, ''failed''::text, ''blocked''::text])))'),
    ('swiri_qa_runs','swiri_qa_runs_workspace_id_fkey','FOREIGN KEY (workspace_id) REFERENCES swiri_workspaces(id) ON DELETE CASCADE'),
    ('swiri_qa_runs','swiri_qa_runs_initiated_by_fkey','FOREIGN KEY (initiated_by) REFERENCES auth.users(id)'),
    ('swiri_audit_events','swiri_audit_events_pkey','PRIMARY KEY (id)'),
    ('swiri_audit_events','swiri_audit_events_actor_type_check','CHECK ((actor_type = ANY (ARRAY[''user''::text, ''system''::text, ''integration''::text])))'),
    ('swiri_audit_events','swiri_audit_events_workspace_id_fkey','FOREIGN KEY (workspace_id) REFERENCES swiri_workspaces(id) ON DELETE RESTRICT'),
    ('swiri_audit_events','swiri_audit_events_actor_id_fkey','FOREIGN KEY (actor_id) REFERENCES auth.users(id) ON DELETE SET NULL'),
    ('swiri_evidence_records','swiri_evidence_records_pkey','PRIMARY KEY (id)'),
    ('swiri_evidence_records','swiri_evidence_records_content_sha256_check','CHECK ((content_sha256 ~ ''^[a-f0-9]{64}$''::text))'),
    ('swiri_evidence_records','swiri_evidence_records_evidence_type_check','CHECK ((evidence_type = ANY (ARRAY[''event_snapshot''::text, ''report''::text, ''file_reference''::text, ''manual_note''::text, ''correction_diff''::text])))'),
    ('swiri_evidence_records','swiri_evidence_records_workspace_id_fkey','FOREIGN KEY (workspace_id) REFERENCES swiri_workspaces(id) ON DELETE CASCADE'),
    ('swiri_evidence_records','swiri_evidence_records_telemetry_event_id_fkey','FOREIGN KEY (telemetry_event_id) REFERENCES swiri_telemetry_events(id) ON DELETE SET NULL'),
    ('swiri_evidence_records','swiri_evidence_records_detection_id_fkey','FOREIGN KEY (detection_id) REFERENCES swiri_detections(id) ON DELETE SET NULL'),
    ('swiri_evidence_records','swiri_evidence_records_captured_by_fkey','FOREIGN KEY (captured_by) REFERENCES auth.users(id)'),
    ('swiri_correction_proposals','swiri_correction_proposals_pkey','PRIMARY KEY (id)'),
    ('swiri_correction_proposals','swiri_correction_proposals_after_sha256_check','CHECK (((after_sha256 IS NULL) OR (after_sha256 ~ ''^[a-f0-9]{64}$''::text)))'),
    ('swiri_correction_proposals','swiri_correction_proposals_before_sha256_check','CHECK (((before_sha256 IS NULL) OR (before_sha256 ~ ''^[a-f0-9]{64}$''::text)))'),
    ('swiri_correction_proposals','swiri_correction_proposals_risk_level_check','CHECK ((risk_level = ANY (ARRAY[''low''::text, ''medium''::text, ''high''::text, ''critical''::text])))'),
    ('swiri_correction_proposals','swiri_correction_proposals_status_check','CHECK ((status = ANY (ARRAY[''draft''::text, ''pending_review''::text, ''approved''::text, ''rejected''::text, ''applied_manually''::text, ''verified''::text, ''cancelled''::text])))'),
    ('swiri_correction_proposals','swiri_correction_proposals_workspace_id_fkey','FOREIGN KEY (workspace_id) REFERENCES swiri_workspaces(id) ON DELETE CASCADE'),
    ('swiri_correction_proposals','swiri_correction_proposals_incident_id_fkey','FOREIGN KEY (incident_id) REFERENCES swiri_incidents(id) ON DELETE SET NULL'),
    ('swiri_correction_proposals','swiri_correction_proposals_detection_id_fkey','FOREIGN KEY (detection_id) REFERENCES swiri_detections(id) ON DELETE SET NULL'),
    ('swiri_correction_proposals','swiri_correction_proposals_created_by_fkey','FOREIGN KEY (created_by) REFERENCES auth.users(id)'),
    ('swiri_correction_proposals','swiri_correction_proposals_reviewed_by_fkey','FOREIGN KEY (reviewed_by) REFERENCES auth.users(id)'),
    ('swiri_correlation_cases','swiri_correlation_cases_pkey','PRIMARY KEY (id)'),
    ('swiri_correlation_cases','swiri_correlation_cases_check','CHECK ((last_seen_at >= first_seen_at))'),
    ('swiri_correlation_cases','swiri_correlation_cases_correlation_strength_check','CHECK ((correlation_strength = ANY (ARRAY[''low''::text, ''moderate''::text, ''high''::text])))'),
    ('swiri_correlation_cases','swiri_correlation_cases_entity_fingerprint_check','CHECK ((entity_fingerprint ~ ''^[a-f0-9]{64}$''::text))'),
    ('swiri_correlation_cases','swiri_correlation_cases_entity_type_check','CHECK ((entity_type = ANY (ARRAY[''repository''::text, ''asset''::text, ''actor''::text])))'),
    ('swiri_correlation_cases','swiri_correlation_cases_event_type_count_check','CHECK ((event_type_count >= 1))'),
    ('swiri_correlation_cases','swiri_correlation_cases_fingerprint_check','CHECK ((fingerprint ~ ''^[a-f0-9]{64}$''::text))'),
    ('swiri_correlation_cases','swiri_correlation_cases_signal_count_check','CHECK ((signal_count >= 2))'),
    ('swiri_correlation_cases','swiri_correlation_cases_source_count_check','CHECK ((source_count >= 1))'),
    ('swiri_correlation_cases','swiri_correlation_cases_status_check','CHECK ((status = ANY (ARRAY[''candidate''::text, ''reviewed''::text, ''dismissed''::text])))'),
    ('swiri_correlation_cases','swiri_correlation_cases_workspace_id_fingerprint_key','UNIQUE (workspace_id, fingerprint)'),
    ('swiri_correlation_cases','swiri_correlation_cases_workspace_id_id_key','UNIQUE (workspace_id, id)'),
    ('swiri_correlation_cases','swiri_correlation_cases_workspace_id_fkey','FOREIGN KEY (workspace_id) REFERENCES swiri_workspaces(id) ON DELETE CASCADE'),
    ('swiri_correlation_cases','swiri_correlation_cases_created_by_fkey','FOREIGN KEY (created_by) REFERENCES auth.users(id)'),
    ('swiri_correlation_evidence','swiri_correlation_evidence_pkey','PRIMARY KEY (id)'),
    ('swiri_correlation_evidence','swiri_correlation_evidence_content_sha256_check','CHECK ((content_sha256 ~ ''^[a-f0-9]{64}$''::text))'),
    ('swiri_correlation_evidence','swiri_correlation_evidence_workspace_id_case_id_telemetry_e_key','UNIQUE (workspace_id, case_id, telemetry_event_id)'),
    ('swiri_correlation_evidence','swiri_correlation_evidence_workspace_id_fkey','FOREIGN KEY (workspace_id) REFERENCES swiri_workspaces(id) ON DELETE CASCADE'),
    ('swiri_correlation_evidence','swiri_correlation_evidence_workspace_id_case_id_fkey','FOREIGN KEY (workspace_id, case_id) REFERENCES swiri_correlation_cases(workspace_id, id) ON DELETE CASCADE'),
    ('swiri_correlation_evidence','swiri_correlation_evidence_workspace_id_telemetry_event_id_fkey','FOREIGN KEY (workspace_id, telemetry_event_id) REFERENCES swiri_telemetry_events(workspace_id, id) ON DELETE CASCADE'),
    ('swiri_correlation_evidence','swiri_correlation_evidence_captured_by_fkey','FOREIGN KEY (captured_by) REFERENCES auth.users(id)'),
    ('swiri_behavior_profiles','swiri_behavior_profiles_pkey','PRIMARY KEY (id)'),
    ('swiri_behavior_profiles','swiri_behavior_profiles_actor_type_check','CHECK ((actor_type = ANY (ARRAY[''human''::text, ''service''::text, ''bot''::text, ''unknown''::text])))'),
    ('swiri_behavior_profiles','swiri_behavior_profiles_baseline_status_check','CHECK ((baseline_status = ANY (ARRAY[''warming''::text, ''active''::text, ''stale''::text])))'),
    ('swiri_behavior_profiles','swiri_behavior_profiles_maturity_status_check','CHECK ((maturity_status = ANY (ARRAY[''warming''::text, ''mature''::text, ''stale''::text, ''review_required''::text])))'),
    ('swiri_behavior_profiles','swiri_behavior_profiles_workspace_id_actor_key_source_key_e_key','UNIQUE (workspace_id, actor_key, source_key, event_type)'),
    ('swiri_behavior_profiles','swiri_behavior_profiles_workspace_id_fkey','FOREIGN KEY (workspace_id) REFERENCES swiri_workspaces(id) ON DELETE CASCADE'),
    ('swiri_behavior_profile_history','swiri_behavior_profile_history_pkey','PRIMARY KEY (id)'),
    ('swiri_behavior_profile_history','swiri_behavior_profile_history_actor_type_check','CHECK ((actor_type = ANY (ARRAY[''human''::text, ''service''::text, ''bot''::text, ''unknown''::text])))'),
    ('swiri_behavior_profile_history','swiri_behavior_profile_history_workspace_id_fkey','FOREIGN KEY (workspace_id) REFERENCES swiri_workspaces(id) ON DELETE CASCADE'),
    ('swiri_behavior_observations','swiri_behavior_observations_pkey','PRIMARY KEY (id)'),
    ('swiri_behavior_observations','swiri_behavior_observations_anomaly_score_check','CHECK (((anomaly_score >= 0) AND (anomaly_score <= 100)))'),
    ('swiri_behavior_observations','swiri_behavior_observations_workspace_id_telemetry_event_id_key','UNIQUE (workspace_id, telemetry_event_id)'),
    ('swiri_behavior_observations','swiri_behavior_observations_workspace_id_fkey','FOREIGN KEY (workspace_id) REFERENCES swiri_workspaces(id) ON DELETE CASCADE'),
    ('swiri_behavior_observations','swiri_behavior_observations_telemetry_event_id_fkey','FOREIGN KEY (telemetry_event_id) REFERENCES swiri_telemetry_events(id) ON DELETE CASCADE'),
    ('swiri_behavior_observations','swiri_behavior_event_workspace_fk','FOREIGN KEY (workspace_id, telemetry_event_id) REFERENCES swiri_telemetry_events(workspace_id, id) ON DELETE CASCADE'),
    ('swiri_collector_sync_receipts','swiri_collector_sync_receipts_pkey','PRIMARY KEY (id)'),
    ('swiri_collector_sync_receipts','swiri_collector_sync_receipts_payload_sha256_check','CHECK ((payload_sha256 ~ ''^[a-f0-9]{64}$''::text))'),
    ('swiri_collector_sync_receipts','swiri_collector_sync_receipts_status_check','CHECK ((status = ANY (ARRAY[''accepted''::text, ''duplicate''::text, ''rejected''::text])))'),
    ('swiri_collector_sync_receipts','swiri_collector_sync_receipts_workspace_id_collector_id_ext_key','UNIQUE (workspace_id, collector_id, external_event_id)'),
    ('swiri_collector_sync_receipts','swiri_collector_sync_receipts_workspace_id_fkey','FOREIGN KEY (workspace_id) REFERENCES swiri_workspaces(id) ON DELETE CASCADE'),
    ('swiri_assistant_usage','swiri_assistant_usage_pkey','PRIMARY KEY (id)'),
    ('swiri_assistant_usage','swiri_assistant_usage_workspace_id_fkey','FOREIGN KEY (workspace_id) REFERENCES swiri_workspaces(id) ON DELETE CASCADE'),
    ('swiri_assistant_usage','swiri_assistant_usage_user_id_fkey','FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE'),
    ('swiri_public_access_counter','swiri_public_access_counter_pkey','PRIMARY KEY (id)'),
    ('swiri_public_access_counter','swiri_public_access_counter_id_check','CHECK ((id = 1))'),
    ('swiri_public_access_counter','swiri_public_access_counter_total_check','CHECK ((total >= 0))'),
    ('swiri_public_access_visitors','swiri_public_access_visitors_pkey','PRIMARY KEY (visitor_id)'),
    ('swiri_public_rate_limits','swiri_public_rate_limits_pkey','PRIMARY KEY (ip_hash)'),
    ('swiri_public_rate_limits','swiri_public_rate_limits_request_count_check','CHECK ((request_count >= 0))')
  ) as t(tbl, cname, cdef)
  loop
    if not exists (select 1 from pg_constraint where conname = r.cname) then
      execute format('alter table public.%I add constraint %I %s', r.tbl, r.cname, r.cdef);
    end if;
  end loop;
end $$;

-- ---------------------------------------------------------------------
-- Funções (conforme exportação; pv_is_conversation_member excluída —
-- pertence a outro produto no mesmo projeto)
-- ---------------------------------------------------------------------

CREATE OR REPLACE FUNCTION private.swiri_has_access(p_workspace_id uuid, p_roles text[] DEFAULT NULL::text[])
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select auth.uid() is not null and exists (
    select 1
    from public.swiri_workspaces w
    where w.id = p_workspace_id
      and (
        w.owner_id = auth.uid()
        or exists (
          select 1 from public.swiri_workspace_members m
          where m.workspace_id = w.id
            and m.user_id = auth.uid()
            and (p_roles is null or m.role = any(p_roles))
        )
      )
  );
$function$;

CREATE OR REPLACE FUNCTION private.swiri_is_workspace_owner(p_workspace_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select auth.uid() is not null and exists (
    select 1 from public.swiri_workspaces w
    where w.id = p_workspace_id and w.owner_id = auth.uid()
  );
$function$;

CREATE OR REPLACE FUNCTION private.swiri_audit_hash()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_previous text;
  v_payload text;
begin
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext(new.workspace_id::text));
  new.created_at := clock_timestamp();
  select a.event_hash into v_previous
  from public.swiri_audit_events a
  where a.workspace_id = new.workspace_id
  order by a.created_at desc, a.id desc
  limit 1;
  new.previous_hash := coalesce(v_previous, 'GENESIS');
  v_payload := new.workspace_id::text || '|' ||
    coalesce(new.actor_id::text,'') || '|' || new.actor_type || '|' ||
    new.entity_type || '|' || coalesce(new.entity_id,'') || '|' ||
    new.event_type || '|' || new.details::text || '|' ||
    new.created_at::text || '|' || new.previous_hash;
  new.event_hash := encode(extensions.digest(convert_to(v_payload,'UTF8'),'sha256'),'hex');
  return new;
end;
$function$;

CREATE OR REPLACE FUNCTION private.swiri_audit_immutable()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  raise exception 'SWIRI audit events are append-only';
end;
$function$;

CREATE OR REPLACE FUNCTION private.swiri_set_updated_at()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  new.updated_at = now();
  return new;
end;
$function$;

CREATE OR REPLACE FUNCTION public.swiri_prevent_workspace_owner_change()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
BEGIN
  IF OLD.owner_id IS DISTINCT FROM NEW.owner_id THEN
    RAISE EXCEPTION 'workspace owner transfer requires the dedicated audited workflow'
      USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION private.swiri_seed_workspace_catalog()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'pg_catalog', 'public', 'private'
AS $function$
begin
  insert into public.swiri_detection_rules
    (workspace_id, rule_key, name, description, event_type, match_conditions, severity, base_score, enabled, created_by)
  values
    (new.id, 'identity-anomaly', 'Anomalia de identidade', 'Investigar uso incomum de conta, sessão ou token.', 'identity.anomaly', '{"risk_indicator":"suspicious"}'::jsonb, 'high', 78, false, new.owner_id),
    (new.id, 'cloud-credential-abuse', 'Abuso de credenciais em nuvem', 'Investigar credenciais expostas, uso atípico e acesso privilegiado.', 'cloud.credential_use', '{"risk_indicator":"suspicious"}'::jsonb, 'critical', 90, false, new.owner_id),
    (new.id, 'ransomware-behavior', 'Indicadores comportamentais de ransomware', 'Investigar sinais comportamentais correlacionados em endpoints.', 'endpoint.ransomware_indicator', '{"risk_indicator":"suspicious"}'::jsonb, 'critical', 95, false, new.owner_id),
    (new.id, 'software-supply-chain', 'Alerta de cadeia de suprimentos', 'Investigar pacote, dependência ou integração de fornecedor suspeita.', 'supply_chain.package_alert', '{"risk_indicator":"suspicious"}'::jsonb, 'high', 82, false, new.owner_id),
    (new.id, 'ai-prompt-injection', 'Possível prompt injection', 'Investigar tentativa de manipulação de instruções, agente ou ferramenta de IA.', 'ai.prompt_injection', '{"risk_indicator":"suspicious"}'::jsonb, 'high', 84, false, new.owner_id),
    (new.id, 'privilege-escalation', 'Escalada de privilégio', 'Investigar concessão ou uso anômalo de privilégios.', 'privilege.escalation', '{"risk_indicator":"suspicious"}'::jsonb, 'critical', 92, false, new.owner_id)
  on conflict (workspace_id, rule_key) do nothing;

  insert into public.swiri_playbooks
    (workspace_id, playbook_key, name, description, category, risk_level, definition, version, requires_approval, enabled, created_by)
  values
    (new.id, 'identity-compromise-triage', 'Triagem de identidade comprometida', 'Validação humana de conta, sessão, token, MFA e acessos relacionados.', 'identity', 'high',
     '[{"step":1,"action":"Confirmar identidade e origem do alerta","mode":"manual"},{"step":2,"action":"Verificar sessões, tokens e autenticações recentes","mode":"manual"},{"step":3,"action":"Revisar privilégios e acessos derivados","mode":"manual"},{"step":4,"action":"Documentar decisão e evidências","mode":"manual"}]'::jsonb, 1, true, true, new.owner_id),
    (new.id, 'ransomware-response-assessment', 'Avaliação de possível ransomware', 'Roteiro de avaliação e escalonamento; não executa contenção automática.', 'endpoint', 'critical',
     '[{"step":1,"action":"Validar sinais e escopo do incidente","mode":"manual"},{"step":2,"action":"Identificar ativos críticos e exposição","mode":"manual"},{"step":3,"action":"Acionar responsável de resposta e continuidade","mode":"manual"},{"step":4,"action":"Registrar decisão de contenção autorizada","mode":"manual"}]'::jsonb, 1, true, true, new.owner_id),
    (new.id, 'cloud-exposure-review', 'Revisão de exposição em nuvem', 'Verificação de identidade, configuração, dados e superfície exposta.', 'cloud', 'high',
     '[{"step":1,"action":"Identificar workload, recurso e proprietário","mode":"manual"},{"step":2,"action":"Verificar credenciais e permissões efetivas","mode":"manual"},{"step":3,"action":"Avaliar exposição e impacto de negócio","mode":"manual"},{"step":4,"action":"Registrar remediação proposta e aprovação","mode":"manual"}]'::jsonb, 1, true, true, new.owner_id),
    (new.id, 'ai-agent-safety-review', 'Revisão de segurança de agente de IA', 'Verificar prompt injection, escopo de ferramentas, dados e ações delegadas.', 'ai_security', 'high',
     '[{"step":1,"action":"Preservar entrada, contexto e saída relevantes","mode":"manual"},{"step":2,"action":"Revisar ferramentas, permissões e fontes externas","mode":"manual"},{"step":3,"action":"Avaliar possível exfiltração ou ação não autorizada","mode":"manual"},{"step":4,"action":"Registrar bloqueios e aprovações necessárias","mode":"manual"}]'::jsonb, 1, true, true, new.owner_id)
  on conflict (workspace_id, playbook_key) do nothing;

  return new;
end;
$function$;

CREATE OR REPLACE FUNCTION public.swiri_ingest_consume_quota(p_credential_id uuid, p_limit integer DEFAULT 60)
 RETURNS boolean
 LANGUAGE plpgsql
 SET search_path TO 'pg_catalog', 'public'
AS $function$
declare
  v_count integer;
begin
  update public.swiri_integration_credentials
  set request_window_started_at = case
        when request_window_started_at < now() - interval '1 minute' then now()
        else request_window_started_at end,
      request_count = case
        when request_window_started_at < now() - interval '1 minute' then 1
        else request_count + 1 end
  where id = p_credential_id and revoked_at is null
  returning request_count into v_count;

  if v_count is null then return false; end if;
  return v_count <= greatest(1, least(p_limit, 600));
end;
$function$;

CREATE OR REPLACE FUNCTION public.swiri_public_counter_consume(p_ip_hash text, p_limit integer DEFAULT 30)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_count integer;
begin
 if p_ip_hash is null or length(p_ip_hash)<32 or length(p_ip_hash)>128 then
  raise exception 'ip_hash inválido';
 end if;
 if p_limit is null or p_limit<1 or p_limit>120 then
  raise exception 'limite inválido';
 end if;
 insert into public.swiri_public_rate_limits(ip_hash,window_started_at,request_count,updated_at)
 values(p_ip_hash,now(),1,now())
 on conflict(ip_hash) do update set
  window_started_at=case when public.swiri_public_rate_limits.window_started_at < now()-interval '1 minute' then now() else public.swiri_public_rate_limits.window_started_at end,
  request_count=case when public.swiri_public_rate_limits.window_started_at < now()-interval '1 minute' then 1 else public.swiri_public_rate_limits.request_count+1 end,
  updated_at=now()
 returning request_count into v_count;
 return v_count<=p_limit;
end;
$function$;

CREATE OR REPLACE FUNCTION public.swiri_register_public_access(p_visitor_id uuid)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_rows bigint := 0;
  v_total bigint;
begin
  if p_visitor_id is null then
    raise exception 'visitor_id obrigatório';
  end if;

  insert into public.swiri_public_access_visitors(visitor_id,last_counted_at)
  values (p_visitor_id, now())
  on conflict (visitor_id) do update
    set last_counted_at = excluded.last_counted_at
    where public.swiri_public_access_visitors.last_counted_at < now() - interval '24 hours';

  get diagnostics v_rows = row_count;

  if v_rows > 0 then
    update public.swiri_public_access_counter
       set total = total + 1, updated_at = now()
     where id = 1;
  end if;

  select total into v_total
    from public.swiri_public_access_counter
   where id = 1;

  return coalesce(v_total, 0);
end;
$function$;

CREATE OR REPLACE FUNCTION public.swiri_assistant_consume_quota(p_workspace_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid := auth.uid();
  v_user_count integer;
  v_workspace_count integer;
begin
  if v_user is null then
    return false;
  end if;
  if not exists (
    select 1 from public.swiri_workspaces w
    where w.id = p_workspace_id and w.owner_id = v_user
  ) and not exists (
    select 1 from public.swiri_workspace_members m
    where m.workspace_id = p_workspace_id and m.user_id = v_user
  ) then
    return false;
  end if;
  select count(*) into v_user_count
  from public.swiri_assistant_usage
  where user_id = v_user and created_at > now() - interval '1 hour';
  if v_user_count >= 20 then
    return false;
  end if;
  select count(*) into v_workspace_count
  from public.swiri_assistant_usage
  where workspace_id = p_workspace_id and created_at > now() - interval '1 hour';
  if v_workspace_count >= 60 then
    return false;
  end if;
  insert into public.swiri_assistant_usage (workspace_id, user_id)
  values (p_workspace_id, v_user);
  return true;
end;
$function$;

CREATE OR REPLACE FUNCTION public.swiri_refresh_behavior_profile(p_workspace_id uuid, p_source text, p_event_type text, p_actor text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
 v_actor_key text; v_sample_count bigint; v_active_days integer; v_span bigint;
 v_bucket_count integer; v_median double precision; v_mad double precision; v_status text; v_last timestamptz;
begin
 if p_workspace_id is null or nullif(btrim(p_source),'') is null or nullif(btrim(p_event_type),'') is null or nullif(btrim(p_actor),'') is null then
  raise exception 'workspace, source, event_type e actor são obrigatórios';
 end if;
 v_actor_key:=encode(extensions.digest(lower(btrim(p_actor)),'sha256'),'hex');
 with matching as (
  select observed_at,floor(extract(epoch from observed_at)/600)::bigint bucket_id
  from public.swiri_telemetry_events where workspace_id=p_workspace_id and source=p_source and event_type=p_event_type
   and lower(btrim(coalesce(payload->>'actor',payload->>'user_id',payload->>'username',payload->>'email',payload->>'service_account','')))=lower(btrim(p_actor))
   and observed_at>=now()-interval '7 days' and observed_at<=now()+interval '5 minutes'
 ), buckets as (select bucket_id,count(*)::double precision n from matching group by bucket_id),
 stats as (
  select (select count(*) from matching) sample_count,
   (select count(distinct observed_at::date) from matching) active_days,
   (select extract(epoch from max(observed_at)-min(observed_at))::bigint from matching) span_seconds,
   (select max(observed_at) from matching) last_seen,
   (select count(*) from buckets) bucket_count,
   (select percentile_cont(0.5) within group(order by n) from buckets) median_n
 )
 select sample_count,active_days,coalesce(span_seconds,0),last_seen,bucket_count,median_n
 into v_sample_count,v_active_days,v_span,v_last,v_bucket_count,v_median from stats;
 select percentile_cont(0.5) within group(order by abs(n-v_median)) into v_mad
 from (select count(*)::double precision n from public.swiri_telemetry_events
  where workspace_id=p_workspace_id and source=p_source and event_type=p_event_type
   and lower(btrim(coalesce(payload->>'actor',payload->>'user_id',payload->>'username',payload->>'email',payload->>'service_account','')))=lower(btrim(p_actor))
   and observed_at>=now()-interval '7 days' and observed_at<=now()+interval '5 minutes'
  group by floor(extract(epoch from observed_at)/600)::bigint) b;
 v_status:=case when coalesce(v_sample_count,0)>=30 and coalesce(v_span,0)>=86400 and coalesce(v_active_days,0)>=2 and coalesce(v_bucket_count,0)>=6 then 'active' else 'warming' end;
 insert into public.swiri_behavior_profiles(workspace_id,actor_key,source_key,event_type,sample_count,median_events_per_10m,mad_events_per_10m,last_observed_at,baseline_status,updated_at,active_days,observation_span_seconds,baseline_version)
 values(p_workspace_id,v_actor_key,p_source,p_event_type,coalesce(v_sample_count,0),coalesce(v_median,0),coalesce(v_mad,0),v_last,v_status,now(),coalesce(v_active_days,0),coalesce(v_span,0),'ueba-lite-2')
 on conflict(workspace_id,actor_key,source_key,event_type) do update set sample_count=excluded.sample_count,median_events_per_10m=excluded.median_events_per_10m,mad_events_per_10m=excluded.mad_events_per_10m,last_observed_at=excluded.last_observed_at,baseline_status=excluded.baseline_status,updated_at=now(),active_days=excluded.active_days,observation_span_seconds=excluded.observation_span_seconds,baseline_version='ueba-lite-2';
 return jsonb_build_object('actor_key',left(v_actor_key,12),'sample_count',coalesce(v_sample_count,0),'active_days',coalesce(v_active_days,0),'observation_span_seconds',coalesce(v_span,0),'active_10m_buckets',coalesce(v_bucket_count,0),'median_events_per_10m',coalesce(v_median,0),'mad_events_per_10m',coalesce(v_mad,0),'baseline_status',v_status,'baseline_version','ueba-lite-2','last_observed_at',v_last);
end; $function$;

-- Versão 5 argumentos (UEBA 2.0), idêntica à migração
-- 20261211140000_ueba_2_0_maturity.sql já versionada:
create or replace function public.swiri_refresh_behavior_profile(
  p_workspace_id uuid,p_source text,p_event_type text,p_actor text,p_actor_type text
) returns jsonb
language plpgsql security definer set search_path=''
as $function$
declare
  v_actor_key text; v_sample_count bigint; v_active_days integer; v_span bigint;
  v_bucket_count integer; v_median double precision; v_mad double precision;
  v_status text; v_maturity text; v_last timestamptz; v_old public.swiri_behavior_profiles%rowtype;
  v_policy jsonb := '{"window_days":14,"minimum_span_days":7,"minimum_active_days":5,"minimum_samples":100,"minimum_active_10m_buckets":30}'::jsonb;
begin
  if p_workspace_id is null or nullif(btrim(p_source),'') is null or nullif(btrim(p_event_type),'') is null
    or nullif(btrim(p_actor),'') is null or p_actor_type is null or p_actor_type not in ('human','service','bot','unknown') then
    raise exception 'workspace, source, event_type, actor e actor_type são obrigatórios';
  end if;
  v_actor_key:=encode(extensions.digest(lower(p_actor_type)||':'||lower(btrim(p_actor)),'sha256'),'hex');
  select * into v_old from public.swiri_behavior_profiles
   where workspace_id=p_workspace_id and actor_key=v_actor_key and source_key=p_source and event_type=p_event_type;
  with matching as (
    select observed_at,floor(extract(epoch from observed_at)/600)::bigint bucket_id
    from public.swiri_telemetry_events
    where workspace_id=p_workspace_id and source=p_source and event_type=p_event_type
      and lower(btrim(coalesce(payload->>'actor',payload->>'user_id',payload->>'username',payload->>'email',payload->>'service_account','')))=lower(btrim(p_actor))
      and (case
        when coalesce(payload->>'is_bot','false')='true' or coalesce(payload->>'bot','false')='true'
          or lower(coalesce(payload->>'actor_type',payload->>'actor_kind',payload->>'identity_type',payload->>'sender_type','')) like '%bot%' then 'bot'
        when coalesce(payload->>'is_service_account','false')='true' or nullif(payload->>'service_account','') is not null
          or lower(coalesce(payload->>'actor_type',payload->>'actor_kind',payload->>'identity_type',payload->>'sender_type','')) ~ 'service|workload|machine' then 'service'
        when lower(coalesce(payload->>'actor_type',payload->>'actor_kind',payload->>'identity_type',payload->>'sender_type','')) in ('human','user') then 'human'
        else 'unknown' end)=p_actor_type
      and observed_at>=now()-interval '14 days' and observed_at<=now()+interval '5 minutes'
  ), buckets as (select bucket_id,count(*)::double precision n from matching group by bucket_id),
  stats as (
    select (select count(*) from matching) sample_count,
      (select count(distinct observed_at::date) from matching) active_days,
      (select extract(epoch from max(observed_at)-min(observed_at))::bigint from matching) span_seconds,
      (select max(observed_at) from matching) last_seen,
      (select count(*) from buckets) bucket_count,
      (select percentile_cont(0.5) within group(order by n) from buckets) median_n
  )
  select sample_count,active_days,coalesce(span_seconds,0),last_seen,bucket_count,median_n
    into v_sample_count,v_active_days,v_span,v_last,v_bucket_count,v_median from stats;
  select percentile_cont(0.5) within group(order by abs(n-v_median)) into v_mad
  from (select count(*)::double precision n from public.swiri_telemetry_events
    where workspace_id=p_workspace_id and source=p_source and event_type=p_event_type
      and lower(btrim(coalesce(payload->>'actor',payload->>'user_id',payload->>'username',payload->>'email',payload->>'service_account','')))=lower(btrim(p_actor))
      and (case
        when coalesce(payload->>'is_bot','false')='true' or coalesce(payload->>'bot','false')='true'
          or lower(coalesce(payload->>'actor_type',payload->>'actor_kind',payload->>'identity_type',payload->>'sender_type','')) like '%bot%' then 'bot'
        when coalesce(payload->>'is_service_account','false')='true' or nullif(payload->>'service_account','') is not null
          or lower(coalesce(payload->>'actor_type',payload->>'actor_kind',payload->>'identity_type',payload->>'sender_type','')) ~ 'service|workload|machine' then 'service'
        when lower(coalesce(payload->>'actor_type',payload->>'actor_kind',payload->>'identity_type',payload->>'sender_type','')) in ('human','user') then 'human'
        else 'unknown' end)=p_actor_type
      and observed_at>=now()-interval '14 days' and observed_at<=now()+interval '5 minutes'
    group by floor(extract(epoch from observed_at)/600)::bigint) b;
  v_status:=case when coalesce(v_sample_count,0)>=30 and coalesce(v_span,0)>=86400 and coalesce(v_active_days,0)>=2 and coalesce(v_bucket_count,0)>=6 then 'active' else 'warming' end;
  v_maturity:=case when coalesce(v_sample_count,0)>=100 and coalesce(v_span,0)>=604800 and coalesce(v_active_days,0)>=5 and coalesce(v_bucket_count,0)>=30 then 'mature' else 'warming' end;
  if v_old.id is not null and (
    v_old.sample_count<>coalesce(v_sample_count,0) or v_old.maturity_status<>v_maturity
    or v_old.baseline_version<>'ueba-2.0'
  ) then
    insert into public.swiri_behavior_profile_history(
      workspace_id,actor_key,source_key,event_type,actor_type,baseline_version,baseline_status,maturity_status,
      sample_count,active_days,observation_span_seconds,active_10m_buckets,median_events_per_10m,mad_events_per_10m,policy
    ) values (
      v_old.workspace_id,v_old.actor_key,v_old.source_key,v_old.event_type,v_old.actor_type,v_old.baseline_version,
      v_old.baseline_status,v_old.maturity_status,v_old.sample_count,v_old.active_days,v_old.observation_span_seconds,
      v_old.active_10m_buckets,v_old.median_events_per_10m,v_old.mad_events_per_10m,v_old.maturity_policy
    );
  end if;
  insert into public.swiri_behavior_profiles(
    workspace_id,actor_key,source_key,event_type,sample_count,median_events_per_10m,mad_events_per_10m,
    last_observed_at,baseline_status,updated_at,active_days,observation_span_seconds,baseline_version,
    actor_type,maturity_status,active_10m_buckets,maturity_policy,maturity_evaluated_at,mature_since
  ) values (
    p_workspace_id,v_actor_key,p_source,p_event_type,coalesce(v_sample_count,0),coalesce(v_median,0),coalesce(v_mad,0),
    v_last,v_status,now(),coalesce(v_active_days,0),coalesce(v_span,0),'ueba-2.0',
    p_actor_type,v_maturity,coalesce(v_bucket_count,0),v_policy,now(),
    case when v_maturity='mature' then coalesce(v_old.mature_since,now()) else null end
  )
  on conflict(workspace_id,actor_key,source_key,event_type) do update set
    sample_count=excluded.sample_count,median_events_per_10m=excluded.median_events_per_10m,
    mad_events_per_10m=excluded.mad_events_per_10m,last_observed_at=excluded.last_observed_at,
    baseline_status=excluded.baseline_status,updated_at=now(),active_days=excluded.active_days,
    observation_span_seconds=excluded.observation_span_seconds,baseline_version='ueba-2.0',
    actor_type=excluded.actor_type,maturity_status=excluded.maturity_status,
    active_10m_buckets=excluded.active_10m_buckets,maturity_policy=excluded.maturity_policy,
    maturity_evaluated_at=now(),mature_since=case when excluded.maturity_status='mature'
      then coalesce(public.swiri_behavior_profiles.mature_since,now()) else null end;
  return jsonb_build_object('actor_key',left(v_actor_key,12),'actor_type',p_actor_type,
    'sample_count',coalesce(v_sample_count,0),'active_days',coalesce(v_active_days,0),
    'observation_span_seconds',coalesce(v_span,0),'active_10m_buckets',coalesce(v_bucket_count,0),
    'median_events_per_10m',coalesce(v_median,0),'mad_events_per_10m',coalesce(v_mad,0),
    'baseline_status',v_status,'maturity_status',v_maturity,'baseline_version','ueba-2.0',
    'maturity_policy',v_policy,'last_observed_at',v_last);
end;
$function$;

-- ---------------------------------------------------------------------
-- RLS ligado em todas as 27 tabelas (consulta 1: rls_ligado=true,
-- rls_forcado=false em todas)
-- ---------------------------------------------------------------------
alter table public.swiri_actions enable row level security;
alter table public.swiri_asset_dependencies enable row level security;
alter table public.swiri_assets enable row level security;
alter table public.swiri_assistant_usage enable row level security;
alter table public.swiri_audit_events enable row level security;
alter table public.swiri_behavior_observations enable row level security;
alter table public.swiri_behavior_profile_history enable row level security;
alter table public.swiri_behavior_profiles enable row level security;
alter table public.swiri_collector_sync_receipts enable row level security;
alter table public.swiri_correction_proposals enable row level security;
alter table public.swiri_correlation_cases enable row level security;
alter table public.swiri_correlation_evidence enable row level security;
alter table public.swiri_detection_rules enable row level security;
alter table public.swiri_detections enable row level security;
alter table public.swiri_evidence_records enable row level security;
alter table public.swiri_incidents enable row level security;
alter table public.swiri_integration_credentials enable row level security;
alter table public.swiri_integrations enable row level security;
alter table public.swiri_playbook_runs enable row level security;
alter table public.swiri_playbooks enable row level security;
alter table public.swiri_public_access_counter enable row level security;
alter table public.swiri_public_access_visitors enable row level security;
alter table public.swiri_public_rate_limits enable row level security;
alter table public.swiri_qa_runs enable row level security;
alter table public.swiri_telemetry_events enable row level security;
alter table public.swiri_workspace_members enable row level security;
alter table public.swiri_workspaces enable row level security;

-- ---------------------------------------------------------------------
-- Policies (consulta 4, exatamente como exportadas)
-- ---------------------------------------------------------------------
drop policy if exists swiri_actions_insert on public.swiri_actions;
create policy swiri_actions_insert on public.swiri_actions as permissive for insert to authenticated
  with check (((proposed_by = ( SELECT auth.uid() AS uid)) AND private.swiri_has_access(workspace_id, ARRAY['owner'::text, 'admin'::text, 'analyst'::text])));
drop policy if exists swiri_actions_select on public.swiri_actions;
create policy swiri_actions_select on public.swiri_actions as permissive for select to authenticated
  using (private.swiri_has_access(workspace_id, NULL::text[]));
drop policy if exists swiri_asset_dependencies_delete on public.swiri_asset_dependencies;
create policy swiri_asset_dependencies_delete on public.swiri_asset_dependencies as permissive for delete to authenticated
  using ((EXISTS ( SELECT 1
   FROM swiri_workspaces w
  WHERE ((w.id = swiri_asset_dependencies.workspace_id) AND ((w.owner_id = ( SELECT auth.uid() AS uid)) OR (EXISTS ( SELECT 1
           FROM swiri_workspace_members m
          WHERE ((m.workspace_id = w.id) AND (m.user_id = ( SELECT auth.uid() AS uid)) AND (m.role = ANY (ARRAY['admin'::text, 'analyst'::text]))))))))));
drop policy if exists swiri_asset_dependencies_insert on public.swiri_asset_dependencies;
create policy swiri_asset_dependencies_insert on public.swiri_asset_dependencies as permissive for insert to authenticated
  with check ((EXISTS ( SELECT 1
   FROM swiri_workspaces w
  WHERE ((w.id = swiri_asset_dependencies.workspace_id) AND ((w.owner_id = ( SELECT auth.uid() AS uid)) OR (EXISTS ( SELECT 1
           FROM swiri_workspace_members m
          WHERE ((m.workspace_id = w.id) AND (m.user_id = ( SELECT auth.uid() AS uid)) AND (m.role = ANY (ARRAY['admin'::text, 'analyst'::text]))))))))));
drop policy if exists swiri_asset_dependencies_update on public.swiri_asset_dependencies;
create policy swiri_asset_dependencies_update on public.swiri_asset_dependencies as permissive for update to authenticated
  using ((EXISTS ( SELECT 1
   FROM swiri_workspaces w
  WHERE ((w.id = swiri_asset_dependencies.workspace_id) AND ((w.owner_id = ( SELECT auth.uid() AS uid)) OR (EXISTS ( SELECT 1
           FROM swiri_workspace_members m
          WHERE ((m.workspace_id = w.id) AND (m.user_id = ( SELECT auth.uid() AS uid)) AND (m.role = ANY (ARRAY['admin'::text, 'analyst'::text]))))))))))
  with check ((EXISTS ( SELECT 1
   FROM swiri_workspaces w
  WHERE ((w.id = swiri_asset_dependencies.workspace_id) AND ((w.owner_id = ( SELECT auth.uid() AS uid)) OR (EXISTS ( SELECT 1
           FROM swiri_workspace_members m
          WHERE ((m.workspace_id = w.id) AND (m.user_id = ( SELECT auth.uid() AS uid)) AND (m.role = ANY (ARRAY['admin'::text, 'analyst'::text]))))))))));
drop policy if exists swiri_asset_dependencies_read on public.swiri_asset_dependencies;
create policy swiri_asset_dependencies_read on public.swiri_asset_dependencies as permissive for select to authenticated
  using ((EXISTS ( SELECT 1
   FROM swiri_workspaces w
  WHERE ((w.id = swiri_asset_dependencies.workspace_id) AND ((w.owner_id = ( SELECT auth.uid() AS uid)) OR (EXISTS ( SELECT 1
           FROM swiri_workspace_members m
          WHERE ((m.workspace_id = w.id) AND (m.user_id = ( SELECT auth.uid() AS uid))))))))));
drop policy if exists swiri_assets_insert on public.swiri_assets;
create policy swiri_assets_insert on public.swiri_assets as permissive for insert to authenticated
  with check (((created_by = ( SELECT auth.uid() AS uid)) AND private.swiri_has_access(workspace_id, ARRAY['owner'::text, 'admin'::text, 'analyst'::text])));
drop policy if exists swiri_assets_select on public.swiri_assets;
create policy swiri_assets_select on public.swiri_assets as permissive for select to authenticated
  using (private.swiri_has_access(workspace_id, NULL::text[]));
drop policy if exists swiri_assets_update on public.swiri_assets;
create policy swiri_assets_update on public.swiri_assets as permissive for update to authenticated
  using (private.swiri_has_access(workspace_id, ARRAY['owner'::text, 'admin'::text, 'analyst'::text]))
  with check (private.swiri_has_access(workspace_id, ARRAY['owner'::text, 'admin'::text, 'analyst'::text]));
drop policy if exists swiri_audit_select on public.swiri_audit_events;
create policy swiri_audit_select on public.swiri_audit_events as permissive for select to authenticated
  using (private.swiri_has_access(workspace_id, NULL::text[]));
drop policy if exists swiri_behavior_observations_read on public.swiri_behavior_observations;
create policy swiri_behavior_observations_read on public.swiri_behavior_observations as permissive for select to authenticated
  using ((EXISTS ( SELECT 1
   FROM swiri_workspaces w
  WHERE ((w.id = swiri_behavior_observations.workspace_id) AND ((w.owner_id = ( SELECT auth.uid() AS uid)) OR (EXISTS ( SELECT 1
           FROM swiri_workspace_members m
          WHERE ((m.workspace_id = w.id) AND (m.user_id = ( SELECT auth.uid() AS uid))))))))));
drop policy if exists swiri_behavior_profile_history_read on public.swiri_behavior_profile_history;
create policy swiri_behavior_profile_history_read on public.swiri_behavior_profile_history as permissive for select to authenticated
  using ((EXISTS ( SELECT 1
   FROM swiri_workspaces w
  WHERE ((w.id = swiri_behavior_profile_history.workspace_id) AND ((w.owner_id = ( SELECT auth.uid() AS uid)) OR (EXISTS ( SELECT 1
           FROM swiri_workspace_members m
          WHERE ((m.workspace_id = w.id) AND (m.user_id = ( SELECT auth.uid() AS uid))))))))));
drop policy if exists swiri_behavior_profiles_read on public.swiri_behavior_profiles;
create policy swiri_behavior_profiles_read on public.swiri_behavior_profiles as permissive for select to authenticated
  using ((EXISTS ( SELECT 1
   FROM swiri_workspaces w
  WHERE ((w.id = swiri_behavior_profiles.workspace_id) AND ((w.owner_id = ( SELECT auth.uid() AS uid)) OR (EXISTS ( SELECT 1
           FROM swiri_workspace_members m
          WHERE ((m.workspace_id = w.id) AND (m.user_id = ( SELECT auth.uid() AS uid))))))))));
drop policy if exists swiri_collector_receipts_select_member on public.swiri_collector_sync_receipts;
create policy swiri_collector_receipts_select_member on public.swiri_collector_sync_receipts as permissive for select to authenticated
  using (((EXISTS ( SELECT 1
   FROM swiri_workspaces w
  WHERE ((w.id = swiri_collector_sync_receipts.workspace_id) AND (w.owner_id = ( SELECT auth.uid() AS uid))))) OR (EXISTS ( SELECT 1
   FROM swiri_workspace_members m
  WHERE ((m.workspace_id = swiri_collector_sync_receipts.workspace_id) AND (m.user_id = ( SELECT auth.uid() AS uid)))))));
drop policy if exists swiri_correction_insert_analyst on public.swiri_correction_proposals;
create policy swiri_correction_insert_analyst on public.swiri_correction_proposals as permissive for insert to authenticated
  with check (((created_by = ( SELECT auth.uid() AS uid)) AND ((EXISTS ( SELECT 1
   FROM swiri_workspaces w
  WHERE ((w.id = swiri_correction_proposals.workspace_id) AND (w.owner_id = ( SELECT auth.uid() AS uid))))) OR (EXISTS ( SELECT 1
   FROM swiri_workspace_members m
  WHERE ((m.workspace_id = swiri_correction_proposals.workspace_id) AND (m.user_id = ( SELECT auth.uid() AS uid)) AND (m.role = ANY (ARRAY['admin'::text, 'analyst'::text]))))))));
drop policy if exists swiri_correction_select_member on public.swiri_correction_proposals;
create policy swiri_correction_select_member on public.swiri_correction_proposals as permissive for select to authenticated
  using (((EXISTS ( SELECT 1
   FROM swiri_workspaces w
  WHERE ((w.id = swiri_correction_proposals.workspace_id) AND (w.owner_id = ( SELECT auth.uid() AS uid))))) OR (EXISTS ( SELECT 1
   FROM swiri_workspace_members m
  WHERE ((m.workspace_id = swiri_correction_proposals.workspace_id) AND (m.user_id = ( SELECT auth.uid() AS uid)))))));
drop policy if exists swiri_correction_update_admin on public.swiri_correction_proposals;
create policy swiri_correction_update_admin on public.swiri_correction_proposals as permissive for update to authenticated
  using (((EXISTS ( SELECT 1
   FROM swiri_workspaces w
  WHERE ((w.id = swiri_correction_proposals.workspace_id) AND (w.owner_id = ( SELECT auth.uid() AS uid))))) OR (EXISTS ( SELECT 1
   FROM swiri_workspace_members m
  WHERE ((m.workspace_id = swiri_correction_proposals.workspace_id) AND (m.user_id = ( SELECT auth.uid() AS uid)) AND (m.role = ANY (ARRAY['admin'::text, 'analyst'::text])))))))
  with check (((EXISTS ( SELECT 1
   FROM swiri_workspaces w
  WHERE ((w.id = swiri_correction_proposals.workspace_id) AND (w.owner_id = ( SELECT auth.uid() AS uid))))) OR (EXISTS ( SELECT 1
   FROM swiri_workspace_members m
  WHERE ((m.workspace_id = swiri_correction_proposals.workspace_id) AND (m.user_id = ( SELECT auth.uid() AS uid)) AND (m.role = ANY (ARRAY['admin'::text, 'analyst'::text])))))));
drop policy if exists swiri_corr_cases_insert_analyst on public.swiri_correlation_cases;
create policy swiri_corr_cases_insert_analyst on public.swiri_correlation_cases as permissive for insert to authenticated
  with check (((created_by = ( SELECT auth.uid() AS uid)) AND private.swiri_has_access(workspace_id, ARRAY['owner'::text, 'admin'::text, 'analyst'::text])));
drop policy if exists swiri_corr_cases_select_member on public.swiri_correlation_cases;
create policy swiri_corr_cases_select_member on public.swiri_correlation_cases as permissive for select to authenticated
  using (private.swiri_has_access(workspace_id, NULL::text[]));
drop policy if exists swiri_corr_cases_update_analyst on public.swiri_correlation_cases;
create policy swiri_corr_cases_update_analyst on public.swiri_correlation_cases as permissive for update to authenticated
  using (private.swiri_has_access(workspace_id, ARRAY['owner'::text, 'admin'::text, 'analyst'::text]))
  with check (private.swiri_has_access(workspace_id, ARRAY['owner'::text, 'admin'::text, 'analyst'::text]));
drop policy if exists swiri_corr_evidence_insert_analyst on public.swiri_correlation_evidence;
create policy swiri_corr_evidence_insert_analyst on public.swiri_correlation_evidence as permissive for insert to authenticated
  with check (((captured_by = ( SELECT auth.uid() AS uid)) AND private.swiri_has_access(workspace_id, ARRAY['owner'::text, 'admin'::text, 'analyst'::text])));
drop policy if exists swiri_corr_evidence_select_member on public.swiri_correlation_evidence;
create policy swiri_corr_evidence_select_member on public.swiri_correlation_evidence as permissive for select to authenticated
  using (private.swiri_has_access(workspace_id, NULL::text[]));
drop policy if exists swiri_rules_insert on public.swiri_detection_rules;
create policy swiri_rules_insert on public.swiri_detection_rules as permissive for insert to authenticated
  with check (((created_by = ( SELECT auth.uid() AS uid)) AND private.swiri_has_access(workspace_id, ARRAY['owner'::text, 'admin'::text])));
drop policy if exists swiri_rules_select on public.swiri_detection_rules;
create policy swiri_rules_select on public.swiri_detection_rules as permissive for select to authenticated
  using (private.swiri_has_access(workspace_id, NULL::text[]));
drop policy if exists swiri_rules_update on public.swiri_detection_rules;
create policy swiri_rules_update on public.swiri_detection_rules as permissive for update to authenticated
  using (private.swiri_has_access(workspace_id, ARRAY['owner'::text, 'admin'::text]))
  with check (private.swiri_has_access(workspace_id, ARRAY['owner'::text, 'admin'::text]));
drop policy if exists swiri_detections_select on public.swiri_detections;
create policy swiri_detections_select on public.swiri_detections as permissive for select to authenticated
  using (private.swiri_has_access(workspace_id, NULL::text[]));
drop policy if exists swiri_evidence_insert_analyst on public.swiri_evidence_records;
create policy swiri_evidence_insert_analyst on public.swiri_evidence_records as permissive for insert to authenticated
  with check (((captured_by = ( SELECT auth.uid() AS uid)) AND ((EXISTS ( SELECT 1
   FROM swiri_workspaces w
  WHERE ((w.id = swiri_evidence_records.workspace_id) AND (w.owner_id = ( SELECT auth.uid() AS uid))))) OR (EXISTS ( SELECT 1
   FROM swiri_workspace_members m
  WHERE ((m.workspace_id = swiri_evidence_records.workspace_id) AND (m.user_id = ( SELECT auth.uid() AS uid)) AND (m.role = ANY (ARRAY['admin'::text, 'analyst'::text]))))))));
drop policy if exists swiri_evidence_select_member on public.swiri_evidence_records;
create policy swiri_evidence_select_member on public.swiri_evidence_records as permissive for select to authenticated
  using (((EXISTS ( SELECT 1
   FROM swiri_workspaces w
  WHERE ((w.id = swiri_evidence_records.workspace_id) AND (w.owner_id = ( SELECT auth.uid() AS uid))))) OR (EXISTS ( SELECT 1
   FROM swiri_workspace_members m
  WHERE ((m.workspace_id = swiri_evidence_records.workspace_id) AND (m.user_id = ( SELECT auth.uid() AS uid)))))));
drop policy if exists swiri_incidents_insert on public.swiri_incidents;
create policy swiri_incidents_insert on public.swiri_incidents as permissive for insert to authenticated
  with check (((created_by = ( SELECT auth.uid() AS uid)) AND private.swiri_has_access(workspace_id, ARRAY['owner'::text, 'admin'::text, 'analyst'::text])));
drop policy if exists swiri_incidents_select on public.swiri_incidents;
create policy swiri_incidents_select on public.swiri_incidents as permissive for select to authenticated
  using (private.swiri_has_access(workspace_id, NULL::text[]));
drop policy if exists swiri_incidents_update on public.swiri_incidents;
create policy swiri_incidents_update on public.swiri_incidents as permissive for update to authenticated
  using (private.swiri_has_access(workspace_id, ARRAY['owner'::text, 'admin'::text, 'analyst'::text]))
  with check (private.swiri_has_access(workspace_id, ARRAY['owner'::text, 'admin'::text, 'analyst'::text]));
drop policy if exists swiri_integration_credentials_deny_client on public.swiri_integration_credentials;
create policy swiri_integration_credentials_deny_client on public.swiri_integration_credentials as permissive for all to anon, authenticated
  using (false)
  with check (false);
drop policy if exists swiri_integrations_insert on public.swiri_integrations;
create policy swiri_integrations_insert on public.swiri_integrations as permissive for insert to authenticated
  with check (((created_by = ( SELECT auth.uid() AS uid)) AND private.swiri_has_access(workspace_id, ARRAY['owner'::text, 'admin'::text])));
drop policy if exists swiri_integrations_select on public.swiri_integrations;
create policy swiri_integrations_select on public.swiri_integrations as permissive for select to authenticated
  using (private.swiri_has_access(workspace_id, ARRAY['owner'::text, 'admin'::text]));
drop policy if exists swiri_integrations_update on public.swiri_integrations;
create policy swiri_integrations_update on public.swiri_integrations as permissive for update to authenticated
  using (private.swiri_has_access(workspace_id, ARRAY['owner'::text, 'admin'::text]))
  with check (private.swiri_has_access(workspace_id, ARRAY['owner'::text, 'admin'::text]));
drop policy if exists swiri_playbook_runs_insert on public.swiri_playbook_runs;
create policy swiri_playbook_runs_insert on public.swiri_playbook_runs as permissive for insert to authenticated
  with check (((proposed_by = ( SELECT auth.uid() AS uid)) AND (status = 'proposed'::text) AND (execution_mode = 'manual_only'::text) AND private.swiri_has_access(workspace_id, ARRAY['owner'::text, 'admin'::text, 'analyst'::text])));
drop policy if exists swiri_playbook_runs_select on public.swiri_playbook_runs;
create policy swiri_playbook_runs_select on public.swiri_playbook_runs as permissive for select to authenticated
  using (private.swiri_has_access(workspace_id, NULL::text[]));
drop policy if exists swiri_playbook_runs_update on public.swiri_playbook_runs;
create policy swiri_playbook_runs_update on public.swiri_playbook_runs as permissive for update to authenticated
  using (private.swiri_has_access(workspace_id, ARRAY['owner'::text, 'admin'::text]))
  with check (private.swiri_has_access(workspace_id, ARRAY['owner'::text, 'admin'::text]));
drop policy if exists swiri_playbooks_insert on public.swiri_playbooks;
create policy swiri_playbooks_insert on public.swiri_playbooks as permissive for insert to authenticated
  with check (((created_by = ( SELECT auth.uid() AS uid)) AND private.swiri_has_access(workspace_id, ARRAY['owner'::text, 'admin'::text])));
drop policy if exists swiri_playbooks_select on public.swiri_playbooks;
create policy swiri_playbooks_select on public.swiri_playbooks as permissive for select to authenticated
  using (private.swiri_has_access(workspace_id, NULL::text[]));
drop policy if exists swiri_playbooks_update on public.swiri_playbooks;
create policy swiri_playbooks_update on public.swiri_playbooks as permissive for update to authenticated
  using (private.swiri_has_access(workspace_id, ARRAY['owner'::text, 'admin'::text]))
  with check (private.swiri_has_access(workspace_id, ARRAY['owner'::text, 'admin'::text]));
drop policy if exists swiri_public_access_counter_deny_client on public.swiri_public_access_counter;
create policy swiri_public_access_counter_deny_client on public.swiri_public_access_counter as permissive for all to anon, authenticated
  using (false)
  with check (false);
drop policy if exists swiri_public_access_visitors_deny_client on public.swiri_public_access_visitors;
create policy swiri_public_access_visitors_deny_client on public.swiri_public_access_visitors as permissive for all to anon, authenticated
  using (false)
  with check (false);
drop policy if exists swiri_public_rate_limits_deny_client on public.swiri_public_rate_limits;
create policy swiri_public_rate_limits_deny_client on public.swiri_public_rate_limits as permissive for all to anon, authenticated
  using (false)
  with check (false);
drop policy if exists swiri_qa_runs_insert on public.swiri_qa_runs;
create policy swiri_qa_runs_insert on public.swiri_qa_runs as permissive for insert to authenticated
  with check ((((initiated_by IS NULL) OR (initiated_by = ( SELECT auth.uid() AS uid))) AND private.swiri_has_access(workspace_id, ARRAY['owner'::text, 'admin'::text])));
drop policy if exists swiri_qa_runs_select on public.swiri_qa_runs;
create policy swiri_qa_runs_select on public.swiri_qa_runs as permissive for select to authenticated
  using (private.swiri_has_access(workspace_id, ARRAY['owner'::text, 'admin'::text, 'analyst'::text]));
drop policy if exists swiri_telemetry_insert on public.swiri_telemetry_events;
create policy swiri_telemetry_insert on public.swiri_telemetry_events as permissive for insert to authenticated
  with check (((ingested_by = ( SELECT auth.uid() AS uid)) AND private.swiri_has_access(workspace_id, ARRAY['owner'::text, 'admin'::text, 'analyst'::text])));
drop policy if exists swiri_telemetry_select on public.swiri_telemetry_events;
create policy swiri_telemetry_select on public.swiri_telemetry_events as permissive for select to authenticated
  using (private.swiri_has_access(workspace_id, NULL::text[]));
drop policy if exists swiri_members_delete on public.swiri_workspace_members;
create policy swiri_members_delete on public.swiri_workspace_members as permissive for delete to authenticated
  using (private.swiri_is_workspace_owner(workspace_id));
drop policy if exists swiri_members_insert on public.swiri_workspace_members;
create policy swiri_members_insert on public.swiri_workspace_members as permissive for insert to authenticated
  with check ((private.swiri_is_workspace_owner(workspace_id) AND (role = ANY (ARRAY['admin'::text, 'analyst'::text, 'viewer'::text]))));
drop policy if exists swiri_members_select on public.swiri_workspace_members;
create policy swiri_members_select on public.swiri_workspace_members as permissive for select to authenticated
  using (((user_id = ( SELECT auth.uid() AS uid)) OR private.swiri_has_access(workspace_id, ARRAY['owner'::text, 'admin'::text])));
drop policy if exists swiri_members_update on public.swiri_workspace_members;
create policy swiri_members_update on public.swiri_workspace_members as permissive for update to authenticated
  using (private.swiri_is_workspace_owner(workspace_id))
  with check ((private.swiri_is_workspace_owner(workspace_id) AND (role = ANY (ARRAY['admin'::text, 'analyst'::text, 'viewer'::text]))));
drop policy if exists swiri_workspaces_insert on public.swiri_workspaces;
create policy swiri_workspaces_insert on public.swiri_workspaces as permissive for insert to authenticated
  with check ((owner_id = ( SELECT auth.uid() AS uid)));
drop policy if exists swiri_workspaces_select on public.swiri_workspaces;
create policy swiri_workspaces_select on public.swiri_workspaces as permissive for select to authenticated
  using (private.swiri_has_access(id, NULL::text[]));
drop policy if exists swiri_workspaces_update on public.swiri_workspaces;
create policy swiri_workspaces_update on public.swiri_workspaces as permissive for update to authenticated
  using (private.swiri_has_access(id, ARRAY['owner'::text, 'admin'::text]))
  with check (private.swiri_has_access(id, ARRAY['owner'::text, 'admin'::text]));

-- ---------------------------------------------------------------------
-- Grants de tabela (consulta 6, exatamente como exportados;
-- nenhum grant para anon)
-- ---------------------------------------------------------------------
revoke all on public.swiri_actions from anon, authenticated;
revoke all on public.swiri_asset_dependencies from anon, authenticated;
revoke all on public.swiri_assets from anon, authenticated;
revoke all on public.swiri_assistant_usage from anon, authenticated;
revoke all on public.swiri_audit_events from anon, authenticated;
revoke all on public.swiri_behavior_observations from anon, authenticated;
revoke all on public.swiri_behavior_profile_history from anon, authenticated;
revoke all on public.swiri_behavior_profiles from anon, authenticated;
revoke all on public.swiri_collector_sync_receipts from anon, authenticated;
revoke all on public.swiri_correction_proposals from anon, authenticated;
revoke all on public.swiri_correlation_cases from anon, authenticated;
revoke all on public.swiri_correlation_evidence from anon, authenticated;
revoke all on public.swiri_detection_rules from anon, authenticated;
revoke all on public.swiri_detections from anon, authenticated;
revoke all on public.swiri_evidence_records from anon, authenticated;
revoke all on public.swiri_incidents from anon, authenticated;
revoke all on public.swiri_integration_credentials from anon, authenticated;
revoke all on public.swiri_integrations from anon, authenticated;
revoke all on public.swiri_playbook_runs from anon, authenticated;
revoke all on public.swiri_playbooks from anon, authenticated;
revoke all on public.swiri_public_access_counter from anon, authenticated;
revoke all on public.swiri_public_access_visitors from anon, authenticated;
revoke all on public.swiri_public_rate_limits from anon, authenticated;
revoke all on public.swiri_qa_runs from anon, authenticated;
revoke all on public.swiri_telemetry_events from anon, authenticated;
revoke all on public.swiri_workspace_members from anon, authenticated;
revoke all on public.swiri_workspaces from anon, authenticated;
grant insert, select on public.swiri_actions to authenticated;
grant delete, insert, references, select, trigger, truncate, update on public.swiri_actions to service_role;
grant delete, insert, select, update on public.swiri_asset_dependencies to authenticated;
grant delete, insert, references, select, trigger, truncate, update on public.swiri_asset_dependencies to service_role;
grant insert, select, update on public.swiri_assets to authenticated;
grant delete, insert, references, select, trigger, truncate, update on public.swiri_assets to service_role;
grant delete, insert, references, select, trigger, truncate, update on public.swiri_assistant_usage to service_role;
grant select on public.swiri_audit_events to authenticated;
grant delete, insert, references, select, trigger, truncate, update on public.swiri_audit_events to service_role;
grant select on public.swiri_behavior_observations to authenticated;
grant delete, insert, references, select, trigger, truncate, update on public.swiri_behavior_observations to service_role;
grant select on public.swiri_behavior_profile_history to authenticated;
grant delete, insert, references, select, trigger, truncate, update on public.swiri_behavior_profile_history to service_role;
grant select on public.swiri_behavior_profiles to authenticated;
grant delete, insert, references, select, trigger, truncate, update on public.swiri_behavior_profiles to service_role;
grant select on public.swiri_collector_sync_receipts to authenticated;
grant delete, insert, references, select, trigger, truncate, update on public.swiri_collector_sync_receipts to service_role;
grant insert, select, update on public.swiri_correction_proposals to authenticated;
grant delete, insert, references, select, trigger, truncate, update on public.swiri_correction_proposals to service_role;
grant insert, select, update on public.swiri_correlation_cases to authenticated;
grant delete, insert, references, select, trigger, truncate, update on public.swiri_correlation_cases to service_role;
grant insert, select on public.swiri_correlation_evidence to authenticated;
grant delete, insert, references, select, trigger, truncate, update on public.swiri_correlation_evidence to service_role;
grant insert, select, update on public.swiri_detection_rules to authenticated;
grant delete, insert, references, select, trigger, truncate, update on public.swiri_detection_rules to service_role;
grant select on public.swiri_detections to authenticated;
grant delete, insert, references, select, trigger, truncate, update on public.swiri_detections to service_role;
grant insert, select on public.swiri_evidence_records to authenticated;
grant delete, insert, references, select, trigger, truncate, update on public.swiri_evidence_records to service_role;
grant insert, select, update on public.swiri_incidents to authenticated;
grant delete, insert, references, select, trigger, truncate, update on public.swiri_incidents to service_role;
grant delete, insert, references, select, trigger, truncate, update on public.swiri_integration_credentials to service_role;
grant insert, select, update on public.swiri_integrations to authenticated;
grant delete, insert, references, select, trigger, truncate, update on public.swiri_integrations to service_role;
grant insert, select, update on public.swiri_playbook_runs to authenticated;
grant delete, insert, references, select, trigger, truncate, update on public.swiri_playbook_runs to service_role;
grant insert, select, update on public.swiri_playbooks to authenticated;
grant delete, insert, references, select, trigger, truncate, update on public.swiri_playbooks to service_role;
grant delete, insert, references, select, trigger, truncate, update on public.swiri_public_access_counter to service_role;
grant delete, insert, references, select, trigger, truncate, update on public.swiri_public_access_visitors to service_role;
grant delete, insert, references, select, trigger, truncate, update on public.swiri_public_rate_limits to service_role;
grant insert, select on public.swiri_qa_runs to authenticated;
grant delete, insert, references, select, trigger, truncate, update on public.swiri_qa_runs to service_role;
grant insert, select on public.swiri_telemetry_events to authenticated;
grant delete, insert, references, select, trigger, truncate, update on public.swiri_telemetry_events to service_role;
grant delete, insert, select, update on public.swiri_workspace_members to authenticated;
grant delete, insert, references, select, trigger, truncate, update on public.swiri_workspace_members to service_role;
grant insert, select, update on public.swiri_workspaces to authenticated;
grant delete, insert, references, select, trigger, truncate, update on public.swiri_workspaces to service_role;

-- ---------------------------------------------------------------------
-- Triggers (13, conforme exportação 7b — nomes, momentos e eventos
-- exatos do banco real; swiri_audit_no_mutation cobre update+delete)
-- ---------------------------------------------------------------------

-- Catálogo padrão ao criar workspace.
drop trigger if exists swiri_workspace_seed_catalog on public.swiri_workspaces;
create trigger swiri_workspace_seed_catalog
  after insert on public.swiri_workspaces
  for each row execute function private.swiri_seed_workspace_catalog();

-- Impedir troca de owner.
drop trigger if exists swiri_workspaces_owner_immutable on public.swiri_workspaces;
create trigger swiri_workspaces_owner_immutable
  before update on public.swiri_workspaces
  for each row execute function public.swiri_prevent_workspace_owner_change();

-- Hash encadeado na inserção da trilha de auditoria.
drop trigger if exists swiri_audit_hash_before_insert on public.swiri_audit_events;
create trigger swiri_audit_hash_before_insert
  before insert on public.swiri_audit_events
  for each row execute function private.swiri_audit_hash();

-- Trilha append-only (update/delete proibidos).
drop trigger if exists swiri_audit_no_mutation on public.swiri_audit_events;
create trigger swiri_audit_no_mutation
  before update or delete on public.swiri_audit_events
  for each row execute function private.swiri_audit_immutable();

-- updated_at automático (9 tabelas, conforme exportação).
drop trigger if exists swiri_actions_updated_at on public.swiri_actions;
create trigger swiri_actions_updated_at
  before update on public.swiri_actions
  for each row execute function private.swiri_set_updated_at();
drop trigger if exists swiri_assets_updated_at on public.swiri_assets;
create trigger swiri_assets_updated_at
  before update on public.swiri_assets
  for each row execute function private.swiri_set_updated_at();
drop trigger if exists swiri_detection_rules_updated_at on public.swiri_detection_rules;
create trigger swiri_detection_rules_updated_at
  before update on public.swiri_detection_rules
  for each row execute function private.swiri_set_updated_at();
drop trigger if exists swiri_detections_updated_at on public.swiri_detections;
create trigger swiri_detections_updated_at
  before update on public.swiri_detections
  for each row execute function private.swiri_set_updated_at();
drop trigger if exists swiri_incidents_updated_at on public.swiri_incidents;
create trigger swiri_incidents_updated_at
  before update on public.swiri_incidents
  for each row execute function private.swiri_set_updated_at();
drop trigger if exists swiri_integrations_updated_at on public.swiri_integrations;
create trigger swiri_integrations_updated_at
  before update on public.swiri_integrations
  for each row execute function private.swiri_set_updated_at();
drop trigger if exists swiri_playbook_runs_updated_at on public.swiri_playbook_runs;
create trigger swiri_playbook_runs_updated_at
  before update on public.swiri_playbook_runs
  for each row execute function private.swiri_set_updated_at();
drop trigger if exists swiri_playbooks_updated_at on public.swiri_playbooks;
create trigger swiri_playbooks_updated_at
  before update on public.swiri_playbooks
  for each row execute function private.swiri_set_updated_at();
drop trigger if exists swiri_workspaces_updated_at on public.swiri_workspaces;
create trigger swiri_workspaces_updated_at
  before update on public.swiri_workspaces
  for each row execute function private.swiri_set_updated_at();

-- Linha única do contador público (inferida: a RPC lê/atualiza id=1).
insert into public.swiri_public_access_counter (id, total)
values (1, 0)
on conflict (id) do nothing;

-- ---------------------------------------------------------------------
-- Grants de EXECUTE das funções (conforme exportação 7a do banco
-- real; postgres é o dono e não precisa de grant).
-- ---------------------------------------------------------------------
-- Helpers de acesso e quota do assistente: authenticated+service_role.
revoke all on function private.swiri_has_access(uuid, text[]) from public, anon;
grant execute on function private.swiri_has_access(uuid, text[]) to authenticated, service_role;
revoke all on function private.swiri_is_workspace_owner(uuid) from public, anon;
grant execute on function private.swiri_is_workspace_owner(uuid) to authenticated, service_role;
revoke all on function public.swiri_assistant_consume_quota(uuid) from public, anon;
grant execute on function public.swiri_assistant_consume_quota(uuid) to authenticated, service_role;
-- Somente servidor (Edge Functions com service_role): quota de
-- ingestão, UEBA (4 e 5 argumentos), contador público e rate limit.
revoke all on function public.swiri_ingest_consume_quota(uuid, integer) from public, anon, authenticated;
grant execute on function public.swiri_ingest_consume_quota(uuid, integer) to service_role;
revoke all on function public.swiri_refresh_behavior_profile(uuid, text, text, text) from public, anon, authenticated;
grant execute on function public.swiri_refresh_behavior_profile(uuid, text, text, text) to service_role;
revoke all on function public.swiri_refresh_behavior_profile(uuid, text, text, text, text) from public, anon, authenticated;
grant execute on function public.swiri_refresh_behavior_profile(uuid, text, text, text, text) to service_role;
revoke all on function public.swiri_register_public_access(uuid) from public, anon, authenticated;
grant execute on function public.swiri_register_public_access(uuid) to service_role;
revoke all on function public.swiri_public_counter_consume(text, integer) from public, anon, authenticated;
grant execute on function public.swiri_public_counter_consume(text, integer) to service_role;
-- Funções de trigger: sem grant (só postgres), exceto a de owner
-- imutável, que também tem execute para service_role no banco real.
revoke all on function private.swiri_audit_hash() from public, anon, authenticated, service_role;
revoke all on function private.swiri_audit_immutable() from public, anon, authenticated, service_role;
revoke all on function private.swiri_seed_workspace_catalog() from public, anon, authenticated, service_role;
revoke all on function private.swiri_set_updated_at() from public, anon, authenticated, service_role;
revoke all on function public.swiri_prevent_workspace_owner_change() from public, anon, authenticated;
grant execute on function public.swiri_prevent_workspace_owner_change() to service_role;
