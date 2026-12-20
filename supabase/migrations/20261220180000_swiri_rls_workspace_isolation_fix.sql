-- SWIRI lote 2 — correcao versionada de isolamento RLS por workspace.
-- A migracao 202612100001_swiri_3_8_evidence_resilience.sql criou policies
-- com `m.workspace_id = workspace_id` sem qualificar a coluna da tabela alvo:
-- dentro da subquery, `workspace_id` resolve para a coluna da tabela interna
-- (swiri_workspace_members), tornando a condicao sempre verdadeira para quem
-- e membro de QUALQUER workspace (risco de leitura cruzada entre tenants).
-- A correcao ja teria sido aplicada direto no banco; esta migracao a versiona
-- para que um rebuild a partir do repositorio nao reintroduza a falha.
-- Idempotente: pode rodar mesmo se o banco ja estiver corrigido.

-- ---------- swiri_evidence_records ----------
drop policy if exists swiri_evidence_select_member on public.swiri_evidence_records;
create policy swiri_evidence_select_member on public.swiri_evidence_records for select to authenticated using (
 exists(select 1 from public.swiri_workspaces w where w.id = swiri_evidence_records.workspace_id and w.owner_id = (select auth.uid()))
 or exists(select 1 from public.swiri_workspace_members m where m.workspace_id = swiri_evidence_records.workspace_id and m.user_id = (select auth.uid()))
);
drop policy if exists swiri_evidence_insert_analyst on public.swiri_evidence_records;
create policy swiri_evidence_insert_analyst on public.swiri_evidence_records for insert to authenticated with check (
 captured_by = (select auth.uid()) and (
  exists(select 1 from public.swiri_workspaces w where w.id = swiri_evidence_records.workspace_id and w.owner_id = (select auth.uid()))
  or exists(select 1 from public.swiri_workspace_members m where m.workspace_id = swiri_evidence_records.workspace_id and m.user_id = (select auth.uid()) and m.role in ('admin','analyst'))
 )
);

-- ---------- swiri_correction_proposals ----------
drop policy if exists swiri_correction_select_member on public.swiri_correction_proposals;
create policy swiri_correction_select_member on public.swiri_correction_proposals for select to authenticated using (
 exists(select 1 from public.swiri_workspaces w where w.id = swiri_correction_proposals.workspace_id and w.owner_id = (select auth.uid()))
 or exists(select 1 from public.swiri_workspace_members m where m.workspace_id = swiri_correction_proposals.workspace_id and m.user_id = (select auth.uid()))
);
drop policy if exists swiri_correction_insert_analyst on public.swiri_correction_proposals;
create policy swiri_correction_insert_analyst on public.swiri_correction_proposals for insert to authenticated with check (
 created_by = (select auth.uid()) and (
  exists(select 1 from public.swiri_workspaces w where w.id = swiri_correction_proposals.workspace_id and w.owner_id = (select auth.uid()))
  or exists(select 1 from public.swiri_workspace_members m where m.workspace_id = swiri_correction_proposals.workspace_id and m.user_id = (select auth.uid()) and m.role in ('admin','analyst'))
 )
);
drop policy if exists swiri_correction_update_admin on public.swiri_correction_proposals;
create policy swiri_correction_update_admin on public.swiri_correction_proposals for update to authenticated using (
 exists(select 1 from public.swiri_workspaces w where w.id = swiri_correction_proposals.workspace_id and w.owner_id = (select auth.uid()))
 or exists(select 1 from public.swiri_workspace_members m where m.workspace_id = swiri_correction_proposals.workspace_id and m.user_id = (select auth.uid()) and m.role in ('admin','analyst'))
) with check (
 exists(select 1 from public.swiri_workspaces w where w.id = swiri_correction_proposals.workspace_id and w.owner_id = (select auth.uid()))
 or exists(select 1 from public.swiri_workspace_members m where m.workspace_id = swiri_correction_proposals.workspace_id and m.user_id = (select auth.uid()) and m.role in ('admin','analyst'))
);

-- ---------- swiri_collector_sync_receipts ----------
drop policy if exists swiri_collector_receipts_select_member on public.swiri_collector_sync_receipts;
create policy swiri_collector_receipts_select_member on public.swiri_collector_sync_receipts for select to authenticated using (
 exists(select 1 from public.swiri_workspaces w where w.id = swiri_collector_sync_receipts.workspace_id and w.owner_id = (select auth.uid()))
 or exists(select 1 from public.swiri_workspace_members m where m.workspace_id = swiri_collector_sync_receipts.workspace_id and m.user_id = (select auth.uid()))
);

-- ---------- Qualificacao explicita nas policies de 202612100002 ----------
-- (w.id = workspace_id ja resolvia para a tabela alvo, mas a forma qualificada
-- elimina ambiguidade e protege contra colunas futuras com o mesmo nome.)
drop policy if exists swiri_behavior_profiles_read on public.swiri_behavior_profiles;
create policy swiri_behavior_profiles_read on public.swiri_behavior_profiles for select to authenticated
using (exists(select 1 from public.swiri_workspaces w where w.id = swiri_behavior_profiles.workspace_id and (w.owner_id = (select auth.uid()) or exists(select 1 from public.swiri_workspace_members m where m.workspace_id = w.id and m.user_id = (select auth.uid())))));
drop policy if exists swiri_behavior_observations_read on public.swiri_behavior_observations;
create policy swiri_behavior_observations_read on public.swiri_behavior_observations for select to authenticated
using (exists(select 1 from public.swiri_workspaces w where w.id = swiri_behavior_observations.workspace_id and (w.owner_id = (select auth.uid()) or exists(select 1 from public.swiri_workspace_members m where m.workspace_id = w.id and m.user_id = (select auth.uid())))));
drop policy if exists swiri_asset_dependencies_read on public.swiri_asset_dependencies;
create policy swiri_asset_dependencies_read on public.swiri_asset_dependencies for select to authenticated
using (exists(select 1 from public.swiri_workspaces w where w.id = swiri_asset_dependencies.workspace_id and (w.owner_id = (select auth.uid()) or exists(select 1 from public.swiri_workspace_members m where m.workspace_id = w.id and m.user_id = (select auth.uid())))));
drop policy if exists swiri_asset_dependencies_insert on public.swiri_asset_dependencies;
create policy swiri_asset_dependencies_insert on public.swiri_asset_dependencies for insert to authenticated
with check (exists(select 1 from public.swiri_workspaces w where w.id = swiri_asset_dependencies.workspace_id and (w.owner_id = (select auth.uid()) or exists(select 1 from public.swiri_workspace_members m where m.workspace_id = w.id and m.user_id = (select auth.uid()) and m.role in ('admin','analyst')))));
drop policy if exists swiri_asset_dependencies_update on public.swiri_asset_dependencies;
create policy swiri_asset_dependencies_update on public.swiri_asset_dependencies for update to authenticated
using (exists(select 1 from public.swiri_workspaces w where w.id = swiri_asset_dependencies.workspace_id and (w.owner_id = (select auth.uid()) or exists(select 1 from public.swiri_workspace_members m where m.workspace_id = w.id and m.user_id = (select auth.uid()) and m.role in ('admin','analyst')))))
with check (exists(select 1 from public.swiri_workspaces w where w.id = swiri_asset_dependencies.workspace_id and (w.owner_id = (select auth.uid()) or exists(select 1 from public.swiri_workspace_members m where m.workspace_id = w.id and m.user_id = (select auth.uid()) and m.role in ('admin','analyst')))));
drop policy if exists swiri_asset_dependencies_delete on public.swiri_asset_dependencies;
create policy swiri_asset_dependencies_delete on public.swiri_asset_dependencies for delete to authenticated
using (exists(select 1 from public.swiri_workspaces w where w.id = swiri_asset_dependencies.workspace_id and (w.owner_id = (select auth.uid()) or exists(select 1 from public.swiri_workspace_members m where m.workspace_id = w.id and m.user_id = (select auth.uid()) and m.role in ('admin','analyst')))));
