-- SWIRI 3.9.2 — persisted, explainable cross-signal correlation cases.
-- Additive only: existing detections, incidents, RLS helpers and evidence remain unchanged.
create table if not exists public.swiri_correlation_cases (
 id uuid primary key default gen_random_uuid(), workspace_id uuid not null references public.swiri_workspaces(id) on delete cascade,
 fingerprint text not null check (fingerprint ~ '^[a-f0-9]{64}$'), title text not null, summary text not null,
 status text not null default 'candidate' check (status in ('candidate','reviewed','dismissed')),
 correlation_strength text not null check (correlation_strength in ('low','moderate','high')),
 signal_count integer not null check (signal_count >= 2), source_count integer not null check (source_count >= 1),
 event_type_count integer not null check (event_type_count >= 1),
 entity_type text not null check (entity_type in ('repository','asset','actor')),
 entity_fingerprint text not null check (entity_fingerprint ~ '^[a-f0-9]{64}$'),
 first_seen_at timestamptz not null, last_seen_at timestamptz not null, correlation_version text not null default '3.9.2',
 created_by uuid not null default auth.uid() references auth.users(id), created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(), unique (workspace_id, fingerprint), unique (workspace_id, id),
 check (last_seen_at >= first_seen_at)
);
create table if not exists public.swiri_correlation_evidence (
 id uuid primary key default gen_random_uuid(), workspace_id uuid not null references public.swiri_workspaces(id) on delete cascade,
 case_id uuid not null, telemetry_event_id uuid not null, source text not null, event_type text not null,
 observed_at timestamptz not null, snapshot jsonb not null default '{}'::jsonb,
 content_sha256 text not null check (content_sha256 ~ '^[a-f0-9]{64}$'),
 captured_by uuid not null default auth.uid() references auth.users(id), captured_at timestamptz not null default now(),
 unique (workspace_id, case_id, telemetry_event_id),
 foreign key (workspace_id, case_id) references public.swiri_correlation_cases(workspace_id, id) on delete cascade,
 foreign key (workspace_id, telemetry_event_id) references public.swiri_telemetry_events(workspace_id, id) on delete cascade
);
create index if not exists swiri_corr_cases_workspace_recent_idx on public.swiri_correlation_cases(workspace_id, last_seen_at desc);
create index if not exists swiri_corr_evidence_case_idx on public.swiri_correlation_evidence(workspace_id, case_id, observed_at desc);
alter table public.swiri_correlation_cases enable row level security;
alter table public.swiri_correlation_evidence enable row level security;
drop policy if exists swiri_corr_cases_select_member on public.swiri_correlation_cases;
create policy swiri_corr_cases_select_member on public.swiri_correlation_cases for select to authenticated using (private.swiri_has_access(workspace_id, NULL::text[]));
drop policy if exists swiri_corr_cases_insert_analyst on public.swiri_correlation_cases;
create policy swiri_corr_cases_insert_analyst on public.swiri_correlation_cases for insert to authenticated with check (created_by = (select auth.uid()) and private.swiri_has_access(workspace_id, ARRAY['owner','admin','analyst']::text[]));
drop policy if exists swiri_corr_cases_update_analyst on public.swiri_correlation_cases;
create policy swiri_corr_cases_update_analyst on public.swiri_correlation_cases for update to authenticated using (private.swiri_has_access(workspace_id, ARRAY['owner','admin','analyst']::text[])) with check (private.swiri_has_access(workspace_id, ARRAY['owner','admin','analyst']::text[]));
drop policy if exists swiri_corr_evidence_select_member on public.swiri_correlation_evidence;
create policy swiri_corr_evidence_select_member on public.swiri_correlation_evidence for select to authenticated using (private.swiri_has_access(workspace_id, NULL::text[]));
drop policy if exists swiri_corr_evidence_insert_analyst on public.swiri_correlation_evidence;
create policy swiri_corr_evidence_insert_analyst on public.swiri_correlation_evidence for insert to authenticated with check (captured_by = (select auth.uid()) and private.swiri_has_access(workspace_id, ARRAY['owner','admin','analyst']::text[]));
revoke all on public.swiri_correlation_cases, public.swiri_correlation_evidence from anon;
revoke all on public.swiri_correlation_cases, public.swiri_correlation_evidence from public;
grant select, insert, update on public.swiri_correlation_cases to authenticated;
grant select, insert on public.swiri_correlation_evidence to authenticated;