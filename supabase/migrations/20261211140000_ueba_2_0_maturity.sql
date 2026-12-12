alter table public.swiri_behavior_profiles
  add column if not exists actor_type text not null default 'unknown',
  add column if not exists maturity_status text not null default 'warming',
  add column if not exists active_10m_buckets integer not null default 0,
  add column if not exists maturity_policy jsonb not null default '{"window_days":14,"minimum_span_days":7,"minimum_active_days":5,"minimum_samples":100,"minimum_active_10m_buckets":30}'::jsonb,
  add column if not exists maturity_evaluated_at timestamptz,
  add column if not exists mature_since timestamptz;

alter table public.swiri_behavior_profiles
  drop constraint if exists swiri_behavior_profiles_actor_type_check;
alter table public.swiri_behavior_profiles
  add constraint swiri_behavior_profiles_actor_type_check check (actor_type in ('human','service','bot','unknown'));
alter table public.swiri_behavior_profiles
  drop constraint if exists swiri_behavior_profiles_maturity_status_check;
alter table public.swiri_behavior_profiles
  add constraint swiri_behavior_profiles_maturity_status_check check (maturity_status in ('warming','mature','stale','review_required'));

create table if not exists public.swiri_behavior_profile_history (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.swiri_workspaces(id) on delete cascade,
  actor_key text not null,
  source_key text not null,
  event_type text not null,
  actor_type text not null check (actor_type in ('human','service','bot','unknown')),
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
create index if not exists swiri_telemetry_ueba_lookup_idx\n  on public.swiri_telemetry_events(workspace_id,source,event_type,observed_at desc);\ncreate index if not exists swiri_behavior_profile_history_workspace_idx
  on public.swiri_behavior_profile_history(workspace_id,captured_at desc);
alter table public.swiri_behavior_profile_history enable row level security;
drop policy if exists swiri_behavior_profile_history_read on public.swiri_behavior_profile_history;
create policy swiri_behavior_profile_history_read on public.swiri_behavior_profile_history
  for select to authenticated using (
    exists (select 1 from public.swiri_workspaces w
      where w.id=swiri_behavior_profile_history.workspace_id
      and (w.owner_id=(select auth.uid()) or exists (
        select 1 from public.swiri_workspace_members m
        where m.workspace_id=w.id and m.user_id=(select auth.uid())
      )))
  );
revoke all on public.swiri_behavior_profile_history from anon, authenticated;
grant select on public.swiri_behavior_profile_history to authenticated;
grant all on public.swiri_behavior_profile_history to service_role;

drop function if exists public.swiri_refresh_behavior_profile(uuid,text,text,text);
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
revoke all on function public.swiri_refresh_behavior_profile(uuid,text,text,text,text) from public,anon,authenticated;
grant execute on function public.swiri_refresh_behavior_profile(uuid,text,text,text,text) to service_role;
