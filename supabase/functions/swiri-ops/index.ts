const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const ALLOWED_ORIGINS = (Deno.env.get("SWIRI_ALLOWED_ORIGINS") || "https://swiri.limavirtual.com.br,https://onsitelimavirtual.github.io").split(",").map(v => v.trim()).filter(Boolean);
const h = { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json" };

function reply(data: unknown, status = 200, origin = "") {
  const headers = new Headers({ "Content-Type": "application/json", "Cache-Control": "no-store", "Vary": "Origin" });
  if (origin && ALLOWED_ORIGINS.includes(origin)) {
    headers.set("Access-Control-Allow-Origin", origin);
    headers.set("Access-Control-Allow-Headers", "authorization, apikey, content-type, x-client-info");
    headers.set("Access-Control-Allow-Methods", "GET, POST, OPTIONS");
  }
  return new Response(JSON.stringify(data), { status, headers });
}
async function db(path: string, method = "GET", body?: unknown, prefer = "return=representation") {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, { method, headers: { ...h, Prefer: prefer }, body: body === undefined ? undefined : JSON.stringify(body) });
  const raw = await r.text(); let data: any = null;
  try { data = raw ? JSON.parse(raw) : null; } catch { data = raw; }
  if (!r.ok) throw new Error(typeof data === "object" ? (data.message || data.details || r.statusText) : String(data));
  return data;
}
async function userFrom(req: Request) {
  const auth = req.headers.get("Authorization") || "";
  if (!auth.startsWith("Bearer ")) throw new Error("Sessão ausente.");
  const r = await fetch(`${SUPABASE_URL}/auth/v1/user`, { headers: { apikey: ANON_KEY, Authorization: auth } });
  if (!r.ok) throw new Error("Sessão inválida ou expirada.");
  return await r.json();
}
async function roleFor(workspaceId: string, userId: string) {
  const ws = await db(`swiri_workspaces?select=id,owner_id&id=eq.${encodeURIComponent(workspaceId)}&limit=1`);
  if (!ws?.length) throw new Error("Workspace não encontrado.");
  if (ws[0].owner_id === userId) return "owner";
  const rows = await db(`swiri_workspace_members?select=role&workspace_id=eq.${encodeURIComponent(workspaceId)}&user_id=eq.${encodeURIComponent(userId)}&limit=1`);
  if (!rows?.length) throw new Error("Acesso negado ao workspace.");
  return String(rows[0].role);
}
async function audit(workspaceId: string, userId: string, entityType: string, entityId: string, eventType: string, details: unknown) {
  await db("swiri_audit_events", "POST", { workspace_id: workspaceId, actor_id: userId, actor_type: "user", entity_type: entityType, entity_id: entityId, event_type: eventType, details });
}
const validText = (v: unknown, max = 240) => typeof v === "string" && v.trim().length > 0 && v.trim().length <= max;

Deno.serve(async (req: Request) => {
  const origin = req.headers.get("Origin") || "";
  if (req.method === "OPTIONS") {
    if (origin && !ALLOWED_ORIGINS.includes(origin)) return reply({ ok: false, error: "Origem não autorizada." }, 403);
    return reply({ ok: true }, 200, origin);
  }
  if (origin && !ALLOWED_ORIGINS.includes(origin)) return reply({ ok: false, error: "Origem não autorizada." }, 403);
  if (!["GET","POST"].includes(req.method)) return reply({ ok: false, error: "Método não permitido." }, 405, origin);
  if (!SUPABASE_URL || !ANON_KEY || !SERVICE_KEY) return reply({ ok: false, error: "Backend sem configuração." }, 503, origin);
  try {
    const user = await userFrom(req);
    const url = new URL(req.url);
    const parts = url.pathname.split("/").filter(Boolean);
    const last = parts[parts.length - 1] || "";
    if (req.method === "GET" && last === "health") return reply({ ok: true, service: "swiri-ops", status: "operational", execution_mode: "manual_only" }, 200, origin);
    if (req.method !== "POST") return reply({ ok: false, error: "Rota não encontrada." }, 404, origin);

    const raw = await req.text();
    if (raw.length > 65536) return reply({ ok: false, error: "Corpo excede 64 KB." }, 413, origin);
    let body: any = {};
    try { body = raw ? JSON.parse(raw) : {}; } catch { return reply({ ok: false, error: "JSON inválido." }, 400, origin); }

    if (last === "playbook-runs") {
      const { workspace_id, playbook_id, incident_id = null, idempotency_key = null } = body;
      if (!validText(workspace_id,64) || !validText(playbook_id,64)) return reply({ ok: false, error: "Workspace e playbook são obrigatórios." }, 400, origin);
      const role = await roleFor(workspace_id, user.id);
      if (!["owner","admin","analyst"].includes(role)) return reply({ ok: false, error: "Perfil sem permissão para propor playbook." }, 403, origin);
      if (idempotency_key !== null && idempotency_key !== undefined && (!validText(idempotency_key,128) || idempotency_key.trim() !== idempotency_key)) return reply({ ok: false, error: "Chave de idempotência inválida (máximo de 128 caracteres, sem espaços externos)." }, 400, origin);
      if (validText(idempotency_key,128)) {
        const existing = await db(`swiri_playbook_runs?select=id,workspace_id,playbook_id,incident_id,proposed_by,status,execution_mode,step_snapshot,idempotency_key,proposed_at,created_at&idempotency_key=eq.${encodeURIComponent(idempotency_key)}&workspace_id=eq.${encodeURIComponent(workspace_id)}&limit=1`);
        if (existing?.length) {
          const prior = existing[0];
          if (prior.playbook_id !== playbook_id || (prior.incident_id || null) !== (incident_id || null) || prior.proposed_by !== user.id) return reply({ ok: false, error: "Chave de idempotência já utilizada em outra proposta." }, 409, origin);
          return reply({ ok: true, run: prior, replayed: true, note: "Solicitação repetida: proposta existente retornada sem criar duplicata." }, 200, origin);
        }
      }
      const playbooks = await db(`swiri_playbooks?select=id,name,definition,enabled,requires_approval,risk_level,workspace_id&id=eq.${encodeURIComponent(playbook_id)}&workspace_id=eq.${encodeURIComponent(workspace_id)}&limit=1`);
      if (!playbooks?.length || !playbooks[0].enabled) return reply({ ok: false, error: "Playbook não encontrado ou desabilitado." }, 404, origin);
      if (incident_id) {
        const incidents = await db(`swiri_incidents?select=id&id=eq.${encodeURIComponent(incident_id)}&workspace_id=eq.${encodeURIComponent(workspace_id)}&limit=1`);
        if (!incidents?.length) return reply({ ok: false, error: "Incidente não pertence ao workspace." }, 404, origin);
      }
      const row = {
        workspace_id, playbook_id, incident_id, proposed_by: user.id, status: "proposed",
        execution_mode: "manual_only", step_snapshot: playbooks[0].definition || [],
        idempotency_key: validText(idempotency_key,128) ? idempotency_key : null
      };
      let created: any;
      try {
        created = await db("swiri_playbook_runs", "POST", row);
      } catch (insertError) {
        if (row.idempotency_key) {
          const raced = await db(`swiri_playbook_runs?select=id,workspace_id,playbook_id,incident_id,proposed_by,status,execution_mode,step_snapshot,idempotency_key,proposed_at,created_at&idempotency_key=eq.${encodeURIComponent(row.idempotency_key)}&workspace_id=eq.${encodeURIComponent(workspace_id)}&limit=1`);
          if (raced?.length) {
            const prior = raced[0];
            if (prior.playbook_id === playbook_id && (prior.incident_id || null) === (incident_id || null) && prior.proposed_by === user.id) {
              return reply({ ok: true, run: prior, replayed: true, note: "Solicitação repetida: proposta existente retornada sem criar duplicata." }, 200, origin);
            }
            return reply({ ok: false, error: "Chave de idempotência já utilizada em outra proposta." }, 409, origin);
          }
        }
        throw insertError;
      }
      const run = created?.[0];
      if (!run) throw new Error("Não foi possível registrar a execução proposta.");
      await audit(workspace_id, user.id, "playbook_run", run.id, "playbook_run.proposed", { playbook: playbooks[0].name, risk_level: playbooks[0].risk_level, execution_mode: "manual_only" });
      return reply({ ok: true, run, note: "Execução proposta. Nenhuma ação externa foi executada." }, 201, origin);
    }

    const decisionMatch = url.pathname.match(/\/playbook-runs\/([0-9a-f-]+)\/decision$/i);
    if (decisionMatch) {
      const runId = decisionMatch[1];
      const { workspace_id, decision, note = "" } = body;
      if (!validText(workspace_id,64) || !["approve","reject"].includes(decision)) return reply({ ok: false, error: "Decisão inválida." }, 400, origin);
      const role = await roleFor(workspace_id, user.id);
      if (!["owner","admin"].includes(role)) return reply({ ok: false, error: "Somente owner/admin pode decidir." }, 403, origin);
      const current = await db(`swiri_playbook_runs?select=id,status,workspace_id,proposed_by&id=eq.${encodeURIComponent(runId)}&workspace_id=eq.${encodeURIComponent(workspace_id)}&limit=1`);
      if (!current?.length || current[0].status !== "proposed") return reply({ ok: false, error: "Execução inexistente ou já decidida." }, 409, origin);
      const status = decision === "approve" ? "approved" : "rejected";
      const updated = await db(`swiri_playbook_runs?id=eq.${encodeURIComponent(runId)}&workspace_id=eq.${encodeURIComponent(workspace_id)}&status=eq.proposed`, "PATCH", {
        status, approved_by: user.id, approval_note: String(note).slice(0,2000), decided_at: new Date().toISOString(), execution_mode: "manual_only"
      });
      if (!updated?.length) return reply({ ok: false, error: "Execução alterada por outro operador." }, 409, origin);
      await audit(workspace_id, user.id, "playbook_run", runId, `playbook_run.${status}`, { note: String(note).slice(0,500), execution_mode: "manual_only" });
      return reply({ ok: true, run: updated[0], note: "Decisão registrada. A aprovação não executa comandos nem altera sistemas externos." }, 200, origin);
    }

    return reply({ ok: false, error: "Rota não encontrada." }, 404, origin);
  } catch (e) {
    const msg = e instanceof Error ? e.message : "Erro interno.";
    const status = /Sessão/i.test(msg) ? 401 : /Acesso negado|Somente|Perfil sem/i.test(msg) ? 403 : 400;
    return reply({ ok: false, error: msg }, status, origin);
  }
});