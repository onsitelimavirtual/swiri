-- SWIRI — membros e convites de workspace (20/12/2026)
-- Idempotente. Aplicar no Supabase ANTES de publicar o frontend novo
-- (o frontend tolera a ausência com mensagem clara, mas convites só
-- funcionam após esta migração).
--
-- Decisões:
-- * Token de convite nunca é gravado em claro: só o hash SHA-256.
--   O token em claro é retornado UMA vez por swiri_create_invite.
-- * Escrita (criar/revogar convite, gerenciar membros) é exclusiva do
--   DONO do workspace; leitura da lista de convites também é do dono
--   (emails convidados são dado pessoal — admin/analyst/viewer não veem).
-- * Aceite exige conta autenticada com o MESMO email do convite
--   (auth.jwt ->> 'email'), para um link vazado não virar acesso de
--   outra pessoa.
-- * Papel 'owner' nunca é concedido por convite nem por edição.

create extension if not exists pgcrypto with schema extensions;

create table if not exists public.swiri_workspace_invites (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.swiri_workspaces(id) on delete cascade,
  email text not null check (email = lower(email) and position('@' in email) > 1),
  role text not null check (role in ('admin','analyst','viewer')),
  token_hash text not null unique,
  expires_at timestamptz not null default (now() + interval '7 days'),
  accepted_at timestamptz,
  accepted_by uuid references auth.users(id) on delete set null,
  revoked_at timestamptz,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

create index if not exists swiri_workspace_invites_workspace_idx
  on public.swiri_workspace_invites (workspace_id, created_at desc);
create index if not exists swiri_workspace_invites_email_idx
  on public.swiri_workspace_invites (email);
create unique index if not exists swiri_workspace_invites_pending_uq
  on public.swiri_workspace_invites (workspace_id, email)
  where accepted_at is null and revoked_at is null;

alter table public.swiri_workspace_invites enable row level security;

revoke all on public.swiri_workspace_invites from anon, authenticated;
grant select on public.swiri_workspace_invites to authenticated;
-- Escrita somente via RPCs security definer abaixo (sem grant de
-- insert/update/delete para authenticated).

drop policy if exists swiri_invites_select_owner on public.swiri_workspace_invites;
create policy swiri_invites_select_owner
  on public.swiri_workspace_invites
  for select to authenticated
  using (private.swiri_is_workspace_owner(workspace_id));

-- ---------------------------------------------------------------------
-- Criar convite (só dono). Retorna o token em claro UMA vez.
-- ---------------------------------------------------------------------
create or replace function public.swiri_create_invite(
  p_workspace_id uuid,
  p_email text,
  p_role text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_email text := lower(trim(coalesce(p_email, '')));
  v_token text;
  v_id uuid;
  v_expires timestamptz;
begin
  if auth.uid() is null then
    raise exception 'Autenticação necessária.' using errcode = '42501';
  end if;
  if not private.swiri_is_workspace_owner(p_workspace_id) then
    raise exception 'Somente o dono do workspace pode convidar membros.' using errcode = '42501';
  end if;
  if v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    raise exception 'Email inválido.' using errcode = '22023';
  end if;
  if p_role not in ('admin','analyst','viewer') then
    raise exception 'Papel inválido.' using errcode = '22023';
  end if;

  -- Revoga convite pendente anterior do mesmo email/workspace.
  update public.swiri_workspace_invites
     set revoked_at = now()
   where workspace_id = p_workspace_id
     and email = v_email
     and accepted_at is null
     and revoked_at is null;

  v_token := encode(extensions.gen_random_bytes(32), 'hex');
  insert into public.swiri_workspace_invites
    (workspace_id, email, role, token_hash, created_by)
  values
    (p_workspace_id, v_email, p_role,
     encode(extensions.digest(v_token, 'sha256'), 'hex'), auth.uid())
  returning id, expires_at into v_id, v_expires;

  return jsonb_build_object(
    'invite_id', v_id,
    'email', v_email,
    'role', p_role,
    'token', v_token,
    'expires_at', v_expires
  );
end;
$function$;

-- ---------------------------------------------------------------------
-- Aceitar convite (conta autenticada, mesmo email do convite).
-- ---------------------------------------------------------------------
create or replace function public.swiri_accept_invite(p_token text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_invite public.swiri_workspace_invites%rowtype;
  v_email text := lower(coalesce(auth.jwt() ->> 'email', ''));
  v_owner uuid;
begin
  if auth.uid() is null then
    raise exception 'Faça login para aceitar o convite.' using errcode = '42501';
  end if;
  if coalesce(trim(p_token), '') = '' then
    raise exception 'Convite inválido.' using errcode = '22023';
  end if;

  select * into v_invite
    from public.swiri_workspace_invites
   where token_hash = encode(extensions.digest(trim(p_token), 'sha256'), 'hex')
   for update;

  if not found then
    raise exception 'Convite inválido.' using errcode = '22023';
  end if;
  if v_invite.revoked_at is not null then
    raise exception 'Este convite foi revogado.' using errcode = '22023';
  end if;
  if v_invite.accepted_at is not null then
    raise exception 'Este convite já foi utilizado.' using errcode = '22023';
  end if;
  if v_invite.expires_at <= now() then
    raise exception 'Este convite expirou. Peça um novo ao dono do workspace.' using errcode = '22023';
  end if;
  if v_email = '' or v_email <> v_invite.email then
    raise exception 'Este convite foi emitido para outro email. Entre com a conta convidada.' using errcode = '42501';
  end if;

  select owner_id into v_owner
    from public.swiri_workspaces
   where id = v_invite.workspace_id;

  if v_owner = auth.uid() then
    raise exception 'Você já é o dono deste workspace.' using errcode = '22023';
  end if;

  insert into public.swiri_workspace_members (workspace_id, user_id, role)
  values (v_invite.workspace_id, auth.uid(), v_invite.role)
  on conflict (workspace_id, user_id)
  do update set role = excluded.role
  where public.swiri_workspace_members.role <> 'owner';

  update public.swiri_workspace_invites
     set accepted_at = now(), accepted_by = auth.uid()
   where id = v_invite.id;

  return jsonb_build_object(
    'workspace_id', v_invite.workspace_id,
    'role', v_invite.role
  );
end;
$function$;

-- ---------------------------------------------------------------------
-- Revogar convite pendente (só dono).
-- ---------------------------------------------------------------------
create or replace function public.swiri_revoke_invite(p_invite_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_workspace uuid;
begin
  if auth.uid() is null then
    raise exception 'Autenticação necessária.' using errcode = '42501';
  end if;
  select workspace_id into v_workspace
    from public.swiri_workspace_invites
   where id = p_invite_id and accepted_at is null and revoked_at is null;
  if not found then
    raise exception 'Convite pendente não encontrado.' using errcode = '22023';
  end if;
  if not private.swiri_is_workspace_owner(v_workspace) then
    raise exception 'Somente o dono do workspace pode revogar convites.' using errcode = '42501';
  end if;
  update public.swiri_workspace_invites
     set revoked_at = now()
   where id = p_invite_id;
  return true;
end;
$function$;

revoke all on function public.swiri_create_invite(uuid, text, text) from public, anon;
revoke all on function public.swiri_accept_invite(text) from public, anon;
revoke all on function public.swiri_revoke_invite(uuid) from public, anon;
grant execute on function public.swiri_create_invite(uuid, text, text) to authenticated;
grant execute on function public.swiri_accept_invite(text) to authenticated;
grant execute on function public.swiri_revoke_invite(uuid) to authenticated;

-- Verificação (sem segredos):
-- select tablename, rowsecurity from pg_tables
--  where tablename = 'swiri_workspace_invites';
-- select proname from pg_proc
--  where proname in ('swiri_create_invite','swiri_accept_invite','swiri_revoke_invite');
