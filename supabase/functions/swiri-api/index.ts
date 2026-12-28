const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const ALLOWED_ORIGINS = (Deno.env.get("SWIRI_ALLOWED_ORIGINS") || "https://swiri.limavirtual.com.br,https://onsitelimavirtual.github.io").split(",").map(v => v.trim()).filter(Boolean);
const headers = (key = SERVICE_KEY) => ({ apikey: key, Authorization: `Bearer ${key}`, "Content-Type": "application/json" });

function response(data: unknown, status = 200, origin = "") {
  const h = new Headers({ "Content-Type": "application/json", "Cache-Control": "no-store", "Vary": "Origin" });
  if (origin && ALLOWED_ORIGINS.includes(origin)) {
    h.set("Access-Control-Allow-Origin", origin);
    h.set("Access-Control-Allow-Headers", "authorization, apikey, content-type, x-client-info");
    h.set("Access-Control-Allow-Methods", "GET, POST, OPTIONS");
  }
  return new Response(JSON.stringify(data), { status, headers: h });
}
function fail(message: string, status = 400, origin = "") { return response({ ok: false, error: message }, status, origin); }
async function db(path: string, method = "GET", body?: unknown, prefer = "return=representation") {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, {
    method, headers: { ...headers(), Prefer: prefer }, body: body === undefined ? undefined : JSON.stringify(body)
  });
  const raw = await r.text();
  let parsed: any = null;
  try { parsed = raw ? JSON.parse(raw) : null; } catch { parsed = raw; }
  if (!r.ok) throw new Error(typeof parsed === "object" ? (parsed.message || parsed.details || r.statusText) : String(parsed));
  return parsed;
}
async function authenticate(req: Request) {
  const auth = req.headers.get("Authorization") || "";
  if (!auth.startsWith("Bearer ")) throw new Error("Sessão ausente. Faça login novamente.");
  const r = await fetch(`${SUPABASE_URL}/auth/v1/user`, { headers: { apikey: ANON_KEY, Authorization: auth } });
  if (!r.ok) throw new Error("Sessão inválida ou expirada.");
  return await r.json();
}
async function access(workspaceId: string, userId: string) {
  const rows = await db(`swiri_workspaces?select=id,owner_id&id=eq.${encodeURIComponent(workspaceId)}&limit=1`);
  if (!rows?.length) throw new Error("Workspace não encontrado.");
  if (rows[0].owner_id === userId) return "owner";
  const members = await db(`swiri_workspace_members?select=role&workspace_id=eq.${encodeURIComponent(workspaceId)}&user_id=eq.${encodeURIComponent(userId)}&limit=1`);
  if (!members?.length) throw new Error("Acesso negado a este workspace.");
  return members[0].role as string;
}
async function audit(workspaceId: string, userId: string, entityType: string, entityId: string | null, eventType: string, details: unknown) {
  await db("swiri_audit_events", "POST", {
    workspace_id: workspaceId, actor_id: userId, actor_type: "user",
    entity_type: entityType, entity_id: entityId, event_type: eventType, details
  });
}
const validSeverity = (v: unknown) => ["low","medium","high","critical"].includes(String(v));
const validText = (v: unknown, max = 240) => typeof v === "string" && v.trim().length > 0 && v.trim().length <= max;

Deno.serve(async (req: Request) => {
  const origin = req.headers.get("Origin") || "";
  if (req.method === "OPTIONS") {
    if (origin && !ALLOWED_ORIGINS.includes(origin)) return fail("Origem não autorizada.", 403);
    return response({ ok: true }, 200, origin);
  }
  if (origin && !ALLOWED_ORIGINS.includes(origin)) return fail("Origem não autorizada.", 403);
  if (!["GET","POST"].includes(req.method)) return fail("Método não permitido.", 405, origin);
  if (!SUPABASE_URL || !ANON_KEY || !SERVICE_KEY) return fail("Backend SWIRI sem configuração de ambiente.", 503, origin);
  try {
    const user = await authenticate(req);
    const url = new URL(req.url);
    const route = url.pathname.split("/").filter(Boolean).pop() || "";
    if (req.method === "GET" && route === "health") return response({ ok: true, service: "swiri-api", status: "operational" }, 200, origin);

    if (req.method === "POST") {
      const raw = await req.text();
      if (raw.length > 262144) return fail("Corpo da solicitação excede 256 KB.", 413, origin);
      let body: any = {};
      try { body = raw ? JSON.parse(raw) : {}; } catch { return fail("JSON inválido."); }

      if (route === "workspace") {
        if (!validText(body.name, 120) || body.name.trim().length < 2) return fail("Informe um nome de workspace válido.");
        const created = await db("swiri_workspaces", "POST", { name: body.name.trim(), owner_id: user.id });
        const ws = created[0];
        await db("swiri_workspace_members", "POST", { workspace_id: ws.id, user_id: user.id, role: "owner" });
        await audit(ws.id, user.id, "workspace", ws.id, "workspace.created", { name: ws.name });
        return response({ ok: true, workspace: ws }, 201, origin);
      }

      if (route === "incidents") {
        const { workspace_id, title, description = "", source = "manual", severity = "medium", confidence = null, metadata = {} } = body;
        if (!validText(workspace_id, 64) || !validText(title, 240) || !validSeverity(severity)) return fail("Dados do incidente inválidos.");
        const role = await access(workspace_id, user.id);
        if (!["owner","admin","analyst"].includes(role)) return fail("Seu perfil não pode registrar incidentes.", 403, origin);
        if (confidence !== null && (typeof confidence !== "number" || confidence < 0 || confidence > 1)) return fail("Confiança deve estar entre 0 e 1.");
        const created = await db("swiri_incidents", "POST", {
          workspace_id, created_by: user.id, title: title.trim(), description: String(description).slice(0,10000),
          source: String(source).slice(0,100), severity, confidence,
          metadata: metadata && typeof metadata === "object" && !Array.isArray(metadata) ? metadata : {}
        });
        await audit(workspace_id, user.id, "incident", created[0].id, "incident.created", { severity, source });
        return response({ ok: true, incident: created[0] }, 201, origin);
      }

      if (route === "actions") {
        const { workspace_id, incident_id, title, rationale = "", action_type = "manual_review", risk = "medium", reversible = true, confidence = 0.5, payload = {}, idempotency_key = null } = body;
        if (!validText(workspace_id,64) || !validText(incident_id,64) || !validText(title,240) || !validSeverity(risk)) return fail("Dados da ação inválidos.");
        const role = await access(workspace_id, user.id);
        if (!["owner","admin","analyst"].includes(role)) return fail("Seu perfil não pode propor ações.", 403, origin);
        if (typeof confidence !== "number" || confidence < 0 || confidence > 1 || typeof reversible !== "boolean") return fail("Parâmetros de risco/confiança inválidos.");
        const incidents = await db(`swiri_incidents?select=id&id=eq.${encodeURIComponent(incident_id)}&workspace_id=eq.${encodeURIComponent(workspace_id)}&limit=1`);
        if (!incidents?.length) return fail("Incidente não pertence a este workspace.", 404, origin);
        const created = await db("swiri_actions", "POST", {
          workspace_id, incident_id, proposed_by: user.id, title: title.trim(), rationale: String(rationale).slice(0,5000),
          action_type: String(action_type).slice(0,80), risk, reversible, confidence, status: "proposed",
          execution_mode: "manual_only", payload: payload && typeof payload === "object" && !Array.isArray(payload) ? payload : {},
          idempotency_key: validText(idempotency_key,128) ? idempotency_key : null
        });
        await audit(workspace_id, user.id, "action", created[0].id, "action.proposed", { risk, reversible, confidence, execution_mode: "manual_only" });
        return response({ ok: true, action: created[0], note: "A proposta foi registrada. Nenhum comando foi executado." }, 201, origin);
      }

      if (route === "telemetry") {
        const { workspace_id, source, event_type, severity = "low", payload = {}, observed_at = null } = body;
        if (!validText(workspace_id,64) || !validText(source,120) || !validText(event_type,160) || !validSeverity(severity)) return fail("Evento de telemetria inválido.");
        const role = await access(workspace_id, user.id);
        if (!["owner","admin","analyst"].includes(role)) return fail("Seu perfil não pode ingerir telemetria.", 403, origin);
        const created = await db("swiri_telemetry_events", "POST", {
          workspace_id, source, event_type, severity, payload: payload && typeof payload === "object" && !Array.isArray(payload) ? payload : {},
          observed_at: observed_at || new Date().toISOString(), ingested_by: user.id
        });
        await audit(workspace_id, user.id, "telemetry", created[0].id, "telemetry.ingested", { source, event_type, severity });
        return response({ ok: true, event: created[0] }, 201, origin);
      }

      const decisionMatch = url.pathname.match(/\/actions\/([0-9a-f-]+)\/decision$/i);
      if (decisionMatch) {
        const actionId = decisionMatch[1];
        const { workspace_id, decision, note = "" } = body;
        if (!validText(workspace_id,64) || !["approve","reject"].includes(decision)) return fail("Decisão inválida.");
        const role = await access(workspace_id, user.id);
        if (!["owner","admin"].includes(role)) return fail("Apenas owner/admin pode decidir ações.", 403, origin);
        const existing = await db(`swiri_actions?select=id,status,incident_id,workspace_id&id=eq.${encodeURIComponent(actionId)}&workspace_id=eq.${encodeURIComponent(workspace_id)}&limit=1`);
        if (!existing?.length || existing[0].status !== "proposed") return fail("Ação inexistente ou já decidida.", 409, origin);
        const status = decision === "approve" ? "approved" : "rejected";
        const updated = await db(`swiri_actions?id=eq.${encodeURIComponent(actionId)}&workspace_id=eq.${encodeURIComponent(workspace_id)}&status=eq.proposed`, "PATCH", {
          status, reviewed_by: user.id, review_note: String(note).slice(0,2000), reviewed_at: new Date().toISOString()
        });
        if (!updated?.length) return fail("Ação já foi alterada por outro operador.", 409, origin);
        await audit(workspace_id, user.id, "action", actionId, `action.${status}`, { note: String(note).slice(0,500) });
        return response({ ok: true, action: updated[0], note: "Decisão registrada. A aprovação não executa comandos no ambiente." }, 200, origin);
      }
      return fail("Rota não encontrada.", 404, origin);
    }

    if (req.method === "GET" && route === "dashboard") {
      const workspaceId = url.searchParams.get("workspace_id") || "";
      if (!validText(workspaceId,64)) return fail("workspace_id obrigatório.");
      await access(workspaceId, user.id);
      const [incidents, actions, telemetry] = await Promise.all([
        db(`swiri_incidents?select=*&workspace_id=eq.${encodeURIComponent(workspaceId)}&order=detected_at.desc&limit=100`),
        db(`swiri_actions?select=*&workspace_id=eq.${encodeURIComponent(workspaceId)}&order=created_at.desc&limit=100`),
        db(`swiri_telemetry_events?select=id,source,event_type,severity,observed_at&workspace_id=eq.${encodeURIComponent(workspaceId)}&order=observed_at.desc&limit=50`)
      ]);
      return response({ ok: true, workspace_id: workspaceId, incidents, actions, telemetry, totals: {
        active_incidents: incidents.filter((i:any) => !["resolved","closed"].includes(i.status)).length,
        pending_approvals: actions.filter((a:any) => a.status === "proposed").length,
        critical_incidents: incidents.filter((i:any) => i.severity === "critical" && !["resolved","closed"].includes(i.status)).length
      } }, 200, origin);
    }
    return fail("Rota não encontrada.", 404, origin);
  } catch (e) {
    const message = e instanceof Error ? e.message : "Erro interno.";
    const status = /Sessão|login/i.test(message) ? 401 : /Acesso negado|perfil não pode|Apenas owner/i.test(message) ? 403 : 400;
    return fail(message, status, origin);
  }
});