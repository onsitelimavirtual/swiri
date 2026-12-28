-- SWIRI 3.12 — Status da seguranca local (agregacao somente leitura).
-- Versao reempacotada em 28/12/2026 apos colagem truncada no celular:
-- 3 funcoes auxiliares internas (sem grant a authenticated; so a principal
-- security definer as chama) + funcao principal fina, mesmo contrato JSON
-- com o front 3.12. Executavel inteiro no computador ou em 6 partes
-- separadas pelo celular (pasta partes/ no pacote de entrega).
-- Fail closed: somente owner ou membro do workspace. Nenhum score.
-- Idempotente.

-- SWIRI 3.12 parte 1 de 6: indices de apoio.
-- Executar sozinha. Depois limpar o editor.
create index if not exists swiri_telemetry_workspace_observed_idx
  on public.swiri_telemetry_events (workspace_id, observed_at);
create index if not exists swiri_detections_workspace_first_seen_idx
  on public.swiri_detections (workspace_id, first_seen_at);
create index if not exists swiri_incidents_workspace_detected_idx
  on public.swiri_incidents (workspace_id, detected_at);

-- SWIRI 3.12 parte 2 de 6: agregacao diaria (interna).
-- Executar sozinha. Depois limpar o editor.
create or replace function public.swiri_lss_daily(
  p_workspace_id uuid, p_start date, p_today date, p_source text)
returns jsonb language sql stable set search_path = ''
as $function$
  select coalesce(jsonb_agg(day_row order by day_row ->> 'day'),
    '[]'::jsonb)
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
      'incidents', coalesce(inc.total, 0)) as day_row
    from generate_series(p_start, p_today, interval '1 day') as d(day)
    left join (
      select (e.observed_at at time zone 'America/Sao_Paulo')::date as day,
        count(*) as total,
        count(*) filter (where lower(e.severity) = 'critical') as critical,
        count(*) filter (where lower(e.severity) = 'high') as high,
        count(*) filter (where lower(e.severity) = 'medium') as medium,
        count(*) filter (where lower(e.severity) = 'low') as low,
        count(*) filter (where lower(e.severity)
          not in ('critical', 'high', 'medium', 'low')) as other
      from public.swiri_telemetry_events e
      where e.workspace_id = p_workspace_id
        and (e.observed_at at time zone 'America/Sao_Paulo')::date
          between p_start and p_today
        and (p_source is null or e.source = p_source)
      group by 1) t on t.day = d.day
    left join (
      select (x.first_seen_at at time zone 'America/Sao_Paulo')::date as day,
        count(*) as total
      from public.swiri_detections x
      where x.workspace_id = p_workspace_id
        and (x.first_seen_at at time zone 'America/Sao_Paulo')::date
          between p_start and p_today
      group by 1) det on det.day = d.day
    left join (
      select (i.detected_at at time zone 'America/Sao_Paulo')::date as day,
        count(*) as total
      from public.swiri_incidents i
      where i.workspace_id = p_workspace_id
        and (i.detected_at at time zone 'America/Sao_Paulo')::date
          between p_start and p_today
      group by 1) inc on inc.day = d.day
  ) rows;
$function$;
revoke all on function
  public.swiri_lss_daily(uuid, date, date, text)
  from public, anon, authenticated;

-- SWIRI 3.12 parte 3 de 6: fila atual (interna).
-- Executar sozinha. Depois limpar o editor.
create or replace function public.swiri_lss_queue(p_workspace_id uuid)
returns jsonb language sql stable set search_path = ''
as $function$
  select jsonb_build_object(
    'open_incidents', (
      select count(*) from public.swiri_incidents i
      where i.workspace_id = p_workspace_id
        and i.status not in ('resolved', 'closed')),
    'open_critical', (
      select count(*) from public.swiri_incidents i
      where i.workspace_id = p_workspace_id
        and i.status not in ('resolved', 'closed')
        and lower(i.severity) = 'critical'),
    'open_high', (
      select count(*) from public.swiri_incidents i
      where i.workspace_id = p_workspace_id
        and i.status not in ('resolved', 'closed')
        and lower(i.severity) = 'high'),
    'open_medium', (
      select count(*) from public.swiri_incidents i
      where i.workspace_id = p_workspace_id
        and i.status not in ('resolved', 'closed')
        and lower(i.severity) = 'medium'),
    'open_low', (
      select count(*) from public.swiri_incidents i
      where i.workspace_id = p_workspace_id
        and i.status not in ('resolved', 'closed')
        and lower(i.severity) = 'low'),
    'pending_approvals', (
      (select count(*) from public.swiri_actions a
        where a.workspace_id = p_workspace_id and a.status = 'proposed')
      +
      (select count(*) from public.swiri_playbook_runs r
        where r.workspace_id = p_workspace_id and r.status = 'proposed')));
$function$;
revoke all on function public.swiri_lss_queue(uuid)
  from public, anon, authenticated;

-- SWIRI 3.12 parte 4 de 6: fontes e cobertura (interna).
-- Executar sozinha. Depois limpar o editor.
create or replace function public.swiri_lss_coverage(p_workspace_id uuid)
returns jsonb language sql stable set search_path = ''
as $function$
  select jsonb_build_object(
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
      where i.workspace_id = p_workspace_id),
    'coverage', jsonb_build_object(
      'ueba_mature', (
        select count(*) from public.swiri_behavior_profiles b
        where b.workspace_id = p_workspace_id
          and b.maturity_status = 'mature'),
      'ueba_warming', (
        select count(*) from public.swiri_behavior_profiles b
        where b.workspace_id = p_workspace_id
          and coalesce(b.maturity_status, 'warming') <> 'mature'),
      'qa_latest', (
        select case when q.id is null then null
          else jsonb_build_object(
            'status', q.status,
            'checks_passed', q.checks_passed,
            'checks_failed', q.checks_failed,
            'checks_blocked', q.checks_blocked,
            'completed_at', q.completed_at,
            'created_at', q.created_at) end
        from (select * from public.swiri_qa_runs
              where workspace_id = p_workspace_id
              order by created_at desc limit 1) q)));
$function$;
revoke all on function public.swiri_lss_coverage(uuid)
  from public, anon, authenticated;

-- SWIRI 3.12 parte 5 de 6: funcao principal do painel.
create or replace function public.swiri_local_security_status(
  p_workspace_id uuid,
  p_days integer default 14,
  p_source text default null)
returns jsonb language plpgsql stable security definer
set search_path = ''
as $function$
declare
  v_user uuid := auth.uid();
  v_days integer;
  v_today date;
  v_start date;
  v_source text := nullif(btrim(coalesce(p_source, '')), '');
  v_cov jsonb;
begin
  if v_user is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;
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
  v_cov := public.swiri_lss_coverage(p_workspace_id);
  return jsonb_build_object(
    'workspace_id', p_workspace_id,
    'days', v_days,
    'timezone', 'America/Sao_Paulo',
    'generated_at', now(),
    'source_filter', v_source,
    'daily', public.swiri_lss_daily(
      p_workspace_id, v_start, v_today, v_source),
    'sources', (
      select coalesce(jsonb_agg(src order by src), '[]'::jsonb)
      from (
        select distinct e.source as src
        from public.swiri_telemetry_events e
        where e.workspace_id = p_workspace_id
          and (e.observed_at at time zone 'America/Sao_Paulo')::date
            between v_start and v_today) s),
    'queue', public.swiri_lss_queue(p_workspace_id),
    'integrations', v_cov -> 'integrations',
    'coverage', v_cov -> 'coverage');
end;
$function$;
revoke all on function
  public.swiri_local_security_status(uuid, integer, text)
  from public, anon;
grant execute on function
  public.swiri_local_security_status(uuid, integer, text)
  to authenticated;

