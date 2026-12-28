-- SWIRI 3.12 — Status da seguranca local (agregacao somente leitura).
-- Retorna contagens diarias de telemetria por severidade, novas deteccoes e
-- incidentes, fila atual, fontes, cobertura UEBA e ultimo QA, sempre restrito
-- ao workspace informado e somente para owner ou membro (fail closed).
-- Nenhum score e calculado aqui: apenas contagens observadas.
-- Idempotente: pode ser executado mais de uma vez sem duplicar objetos.

create index if not exists swiri_telemetry_workspace_observed_idx
  on public.swiri_telemetry_events (workspace_id, observed_at);
create index if not exists swiri_detections_workspace_first_seen_idx
  on public.swiri_detections (workspace_id, first_seen_at);
create index if not exists swiri_incidents_workspace_detected_idx
  on public.swiri_incidents (workspace_id, detected_at);

create or replace function public.swiri_local_security_status(
  p_workspace_id uuid,
  p_days integer default 14,
  p_source text default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_user uuid := auth.uid();
  v_days integer;
  v_today date;
  v_start date;
  v_source text := nullif(btrim(coalesce(p_source, '')), '');
  v_result jsonb;
begin
  if v_user is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;

  -- Fail closed: somente owner ou membro do workspace le o status.
  if not exists (
    select 1 from public.swiri_workspaces w
    where w.id = p_workspace_id and w.owner_id = v_user
  ) and not exists (
    select 1 from public.swiri_workspace_members m
    where m.workspace_id = p_workspace_id and m.user_id = v_user
  ) then
    raise exception 'workspace_access_denied' using errcode = '42501';
  end if;

  v_days := case when p_days in (7, 14, 30) then p_days else 14 end;
  v_today := (now() at time zone 'America/Sao_Paulo')::date;
  v_start := v_today - (v_days - 1);

  select jsonb_build_object(
    'workspace_id', p_workspace_id,
    'days', v_days,
    'timezone', 'America/Sao_Paulo',
    'generated_at', now(),
    'source_filter', v_source,
    'daily', (
      select coalesce(jsonb_agg(day_row order by day_row ->> 'day'), '[]'::jsonb)
      from (
        select jsonb_build_object(
          'day', to_char(d.day, 'YYYY-MM-DD'),
          'total', coalesce(t.total, 0),
          'critical', coalesce(t.critical, 0),
          'high', coalesce(t.high, 0),
          'medium', coalesce(t.medium, 0),
          'low', coalesce(t.low, 0),
          'other', coalesce(t.other, 0),
          'detections', coalesce(det.total, 0),
          'incidents', coalesce(inc.total, 0)
        ) as day_row
        from generate_series(v_start, v_today, interval '1 day') as d(day)
        left join (
          select (e.observed_at at time zone 'America/Sao_Paulo')::date as day,
            count(*) as total,
            count(*) filter (where lower(e.severity) = 'critical') as critical,
            count(*) filter (where lower(e.severity) = 'high') as high,
            count(*) filter (where lower(e.severity) = 'medium') as medium,
            count(*) filter (where lower(e.severity) = 'low') as low,
            count(*) filter (where lower(e.severity) not in ('critical', 'high', 'medium', 'low')) as other
          from public.swiri_telemetry_events e
          where e.workspace_id = p_workspace_id
            and (e.observed_at at time zone 'America/Sao_Paulo')::date between v_start and v_today
            and (v_source is null or e.source = v_source)
          group by 1
        ) t on t.day = d.day
        left join (
          select (x.first_seen_at at time zone 'America/Sao_Paulo')::date as day,
            count(*) as total
          from public.swiri_detections x
          where x.workspace_id = p_workspace_id
            and (x.first_seen_at at time zone 'America/Sao_Paulo')::date between v_start and v_today
          group by 1
        ) det on det.day = d.day
        left join (
          select (i.detected_at at time zone 'America/Sao_Paulo')::date as day,
            count(*) as total
          from public.swiri_incidents i
          where i.workspace_id = p_workspace_id
            and (i.detected_at at time zone 'America/Sao_Paulo')::date between v_start and v_today
          group by 1
        ) inc on inc.day = d.day
      ) rows
    ),
    'sources', (
      select coalesce(jsonb_agg(src order by src), '[]'::jsonb)
      from (
        select distinct e.source as src
        from public.swiri_telemetry_events e
        where e.workspace_id = p_workspace_id
          and (e.observed_at at time zone 'America/Sao_Paulo')::date between v_start and v_today
      ) s
    ),
    'queue', jsonb_build_object(
      'open_incidents', (
        select count(*) from public.swiri_incidents i
        where i.workspace_id = p_workspace_id
          and i.status not in ('resolved', 'closed')
      ),
      'open_critical', (
        select count(*) from public.swiri_incidents i
        where i.workspace_id = p_workspace_id
          and i.status not in ('resolved', 'closed')
          and lower(i.severity) = 'critical'
      ),
      'open_high', (
        select count(*) from public.swiri_incidents i
        where i.workspace_id = p_workspace_id
          and i.status not in ('resolved', 'closed')
          and lower(i.severity) = 'high'
      ),
      'open_medium', (
        select count(*) from public.swiri_incidents i
        where i.workspace_id = p_workspace_id
          and i.status not in ('resolved', 'closed')
          and lower(i.severity) = 'medium'
      ),
      'open_low', (
        select count(*) from public.swiri_incidents i
        where i.workspace_id = p_workspace_id
          and i.status not in ('resolved', 'closed')
          and lower(i.severity) = 'low'
      ),
      'pending_approvals', (
        (select count(*) from public.swiri_actions a
          where a.workspace_id = p_workspace_id and a.status = 'proposed')
        +
        (select count(*) from public.swiri_playbook_runs r
          where r.workspace_id = p_workspace_id and r.status = 'proposed')
      )
    ),
    'integrations', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'name', i.display_name,
        'provider', i.provider,
        'status', i.status,
        'last_seen_at', i.last_seen_at,
        'last_error_code', i.last_error_code,
        'last_error_at', i.last_error_at
      ) order by i.display_name), '[]'::jsonb)
      from public.swiri_integrations i
      where i.workspace_id = p_workspace_id
    ),
    'coverage', jsonb_build_object(
      'ueba_mature', (
        select count(*) from public.swiri_behavior_profiles b
        where b.workspace_id = p_workspace_id and b.maturity_status = 'mature'
      ),
      'ueba_warming', (
        select count(*) from public.swiri_behavior_profiles b
        where b.workspace_id = p_workspace_id
          and coalesce(b.maturity_status, 'warming') <> 'mature'
      ),
      'qa_latest', (
        select case when q.id is null then null else jsonb_build_object(
          'status', q.status,
          'checks_passed', q.checks_passed,
          'checks_failed', q.checks_failed,
          'checks_blocked', q.checks_blocked,
          'completed_at', q.completed_at,
          'created_at', q.created_at
        ) end
        from (select * from public.swiri_qa_runs
              where workspace_id = p_workspace_id
              order by created_at desc limit 1) q
      )
    )
  ) into v_result;

  return v_result;
end;
$function$;

revoke all on function public.swiri_local_security_status(uuid, integer, text)
  from public, anon;
grant execute on function public.swiri_local_security_status(uuid, integer, text)
  to authenticated;
