-- SWIRI lote 2 — quota e auditoria minima do assistente IA.
-- Limites: 20 consultas/hora por usuario e 60 consultas/hora por workspace.
-- A tabela guarda apenas metadados (quem, onde, quando) — nunca o conteudo
-- da pergunta ou da resposta. Idempotente.

create table if not exists public.swiri_assistant_usage (
 id uuid primary key default gen_random_uuid(),
 workspace_id uuid not null references public.swiri_workspaces(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 created_at timestamptz not null default now()
);
create index if not exists swiri_assistant_usage_user_time_idx
 on public.swiri_assistant_usage(user_id, created_at desc);
create index if not exists swiri_assistant_usage_workspace_time_idx
 on public.swiri_assistant_usage(workspace_id, created_at desc);
alter table public.swiri_assistant_usage enable row level security;
revoke all on public.swiri_assistant_usage from public, anon, authenticated;
-- Sem policies: acesso direto negado. Somente a RPC abaixo le/escreve.

create or replace function public.swiri_assistant_consume_quota(p_workspace_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
 v_user uuid := auth.uid();
 v_user_count integer;
 v_workspace_count integer;
begin
 if v_user is null then
  return false;
 end if;
 -- Fail closed: somente owner ou membro do workspace consome quota.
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

revoke all on function public.swiri_assistant_consume_quota(uuid) from public, anon;
grant execute on function public.swiri_assistant_consume_quota(uuid) to authenticated;
