import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.95.0";

const URL = Deno.env.get("SUPABASE_URL") || "";
const ANON = Deno.env.get("SUPABASE_ANON_KEY") || "";
const ALLOWED = (Deno.env.get("SWIRI_ALLOWED_ORIGINS") || "https://swiri.limavirtual.com.br,https://onsitelimavirtual.github.io")
  .split(",").map(v => v.trim()).filter(Boolean);

const response = (status:number, body:unknown, origin:string) => new Response(JSON.stringify(body), {
  status, headers: {
    "Content-Type":"application/json", "Cache-Control":"no-store", "Vary":"Origin",
    "Access-Control-Allow-Origin": ALLOWED.includes(origin) ? origin : "null",
    "Access-Control-Allow-Headers":"authorization, apikey, content-type, x-client-info",
    "Access-Control-Allow-Methods":"POST, OPTIONS"
  }
});
const sha256 = async (value:string) => {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value));
  return Array.from(new Uint8Array(digest)).map(x=>x.toString(16).padStart(2,"0")).join("");
};
const clean = (v:unknown,max=160) => String(v ?? "").replace(/[\u0000-\u001f\u007f]/g," ").trim().slice(0,max);
const norm = (v:unknown) => clean(v,240).toLowerCase();
const stable = (v:unknown):string => {
  if (Array.isArray(v)) return `[${v.map(stable).join(",")}]`;
  if (v && typeof v === "object") return `{${Object.keys(v as object).sort().map(k=>JSON.stringify(k)+":"+stable((v as any)[k])).join(",")}}`;
  return JSON.stringify(v);
};

// Only identifiers that can support a meaningful relationship are considered.
// Raw values are never persisted in the correlation graph or evidence snapshot.
async function entityRefs(payload:any) {
  const candidates:[string,unknown][] = [
    ["repository",payload?.repository || payload?.repo || payload?.repository_full_name],
    ["asset",payload?.asset_key || payload?.asset_id],
    ["actor",payload?.actor_id || payload?.user_id || payload?.username]
  ];
  const refs:{type:string,fingerprint:string}[]=[];
  for (const [type,value] of candidates) {
    const valueNorm=norm(value);
    if (valueNorm) refs.push({type,fingerprint:await sha256(type+"|"+valueNorm)});
  }
  return refs;
}
function strength(sourceCount:number,typeCount:number) {
  if (sourceCount>=3 || (sourceCount>=2 && typeCount>=3)) return "high";
  if (sourceCount>=2 && typeCount>=2) return "moderate";
  return "low";
}
function snapshot(event:any, entityType:string, entityFingerprint:string) {
  const payload=event.payload && typeof event.payload==="object" ? event.payload : {};
  return {
    source:clean(event.source,80),
    event_type:clean(event.event_type,120),
    observed_at:event.observed_at,
    entity_type:entityType,
    entity_reference_sha256:entityFingerprint,
    payload_keys:Object.keys(payload).filter(k=>/^[a-zA-Z0-9_.-]{1,64}$/.test(k)).sort().slice(0,40)
  };
}

Deno.serve(async (req:Request) => {
  const origin=req.headers.get("Origin")||"";
  if (req.method==="OPTIONS") {
    const headers=new Headers({"Cache-Control":"no-store","Vary":"Origin",
      "Access-Control-Allow-Origin":ALLOWED.includes(origin)?origin:"null",
      "Access-Control-Allow-Headers":"authorization, apikey, content-type, x-client-info",
      "Access-Control-Allow-Methods":"POST, OPTIONS"});
    return new Response(null,{status:204,headers});
  }
  if (!ALLOWED.includes(origin)) return response(403,{ok:false,error:"Origem não autorizada."},origin);
  if (req.method!=="POST") return response(405,{ok:false,error:"Método não permitido."},origin);
  if (!URL || !ANON) return response(503,{ok:false,error:"Configuração Supabase incompleta."},origin);
  const auth=req.headers.get("Authorization")||"";
  if (!auth.startsWith("Bearer ")) return response(401,{ok:false,error:"Sessão ausente."},origin);

  try {
    const sb=createClient(URL,ANON,{global:{headers:{Authorization:auth}},auth:{persistSession:false,autoRefreshToken:false}});
    const {data:userData,error:userError}=await sb.auth.getUser();
    if (userError || !userData.user) return response(401,{ok:false,error:"Sessão inválida ou expirada."},origin);
    const body=await req.json();
    const workspaceId=clean(body?.workspace_id,64);
    if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(workspaceId))
      return response(400,{ok:false,error:"workspace_id inválido."},origin);
    const hoursRaw=Number(body?.hours ?? 24);
    const hours=Number.isFinite(hoursRaw)?Math.max(1,Math.min(168,Math.floor(hoursRaw))):24;

    // The user's JWT and RLS govern every read and write; no service-role key is used.
    const {data:workspace,error:workspaceError}=await sb.from("swiri_workspaces")
      .select("id").eq("id",workspaceId).maybeSingle();
    if (workspaceError || !workspace) return response(403,{ok:false,error:"Workspace não acessível por esta sessão."},origin);

    const since=new Date(Date.now()-hours*3600000).toISOString();
    const {data:events,error:eventError}=await sb.from("swiri_telemetry_events")
      .select("id,source,event_type,observed_at,payload")
      .eq("workspace_id",workspaceId).gte("observed_at",since)
      .order("observed_at",{ascending:false}).limit(500);
    if (eventError) return response(502,{ok:false,error:"Falha ao consultar telemetria autorizada.",code:eventError.code||"QUERY_FAILED"},origin);

    const groups=new Map<string,{entityType:string,entityFingerprint:string,events:any[]}>();
    for (const event of (events||[])) {
      for (const ref of await entityRefs(event.payload||{})) {
        const key=ref.type+":"+ref.fingerprint;
        const group=groups.get(key)||{entityType:ref.type,entityFingerprint:ref.fingerprint,events:[]};
        group.events.push(event); groups.set(key,group);
      }
    }

    const candidates=[];
    for (const group of groups.values()) {
      const unique=new Map<string,any>();
      for (const e of group.events) unique.set(e.id,e);
      const items=[...unique.values()];
      const sources=new Set(items.map(e=>clean(e.source,80)));
      const types=new Set(items.map(e=>clean(e.event_type,120)));
      // Require independent signal diversity. Repeated events of one type/source alone
      // are not promoted to a correlation case.
      if (items.length<2 || (sources.size<2 && types.size<2)) continue;
      items.sort((a,b)=>new Date(a.observed_at).getTime()-new Date(b.observed_at).getTime());
      const first=items[0].observed_at, last=items[items.length-1].observed_at;
      const eventIds=items.map(e=>e.id).sort();
      const fingerprint=await sha256([workspaceId,"3.9.2",group.entityType,group.entityFingerprint,...eventIds].join("|"));
      const caseTitle=group.entityType==="repository"?"Cross-signal repository correlation":
        group.entityType==="asset"?"Cross-signal asset correlation":"Cross-signal actor correlation";
      const caseSummary=`${items.length} eventos correlacionados por referência ${group.entityType} pseudonimizada; ${sources.size} fonte(s), ${types.size} tipo(s). Associação exploratória, não confirmação de ataque.`;
      const level=strength(sources.size,types.size);
      candidates.push({workspace_id:workspaceId,fingerprint,title:caseTitle,summary:caseSummary,status:"candidate",
        correlation_strength:level,signal_count:items.length,source_count:sources.size,event_type_count:types.size,
        entity_type:group.entityType,entity_fingerprint:group.entityFingerprint,first_seen_at:first,last_seen_at:last,
        correlation_version:"3.9.2",created_by:userData.user.id,items});
    }
    candidates.sort((a,b)=>b.source_count-a.source_count||b.signal_count-a.signal_count);
    const persisted=[];
    for (const c of candidates.slice(0,30)) {
      const {items,...row}=c;
      const {error:insertError}=await sb.from("swiri_correlation_cases")
        .upsert(row,{onConflict:"workspace_id,fingerprint",ignoreDuplicates:true});
      if (insertError) return response(502,{ok:false,error:"Falha ao persistir caso de correlação.",code:insertError.code||"CASE_WRITE_FAILED"},origin);
      const {data:caseRow,error:caseError}=await sb.from("swiri_correlation_cases")
        .select("id,fingerprint,title,summary,status,correlation_strength,signal_count,source_count,event_type_count,entity_type,first_seen_at,last_seen_at,created_at")
        .eq("workspace_id",workspaceId).eq("fingerprint",c.fingerprint).maybeSingle();
      if (caseError || !caseRow) return response(502,{ok:false,error:"Caso persistido, mas não pôde ser relido pela sessão.",code:caseError?.code||"CASE_READ_FAILED"},origin);
      const evidenceRows=[];
      for (const event of items) {
        const snap=snapshot(event,c.entity_type,c.entity_fingerprint);
        evidenceRows.push({workspace_id:workspaceId,case_id:caseRow.id,telemetry_event_id:event.id,
          source:clean(event.source,80),event_type:clean(event.event_type,120),observed_at:event.observed_at,
          snapshot:snap,content_sha256:await sha256(stable(snap)),captured_by:userData.user.id});
      }
      const {error:evidenceError}=await sb.from("swiri_correlation_evidence")
        .upsert(evidenceRows,{onConflict:"workspace_id,case_id,telemetry_event_id",ignoreDuplicates:true});
      if (evidenceError) return response(502,{ok:false,error:"Caso criado, mas a cadeia de evidências não foi concluída.",code:evidenceError.code||"EVIDENCE_WRITE_FAILED"},origin);
      const {data:storedEvidence,error:evidenceReadError}=await sb.from("swiri_correlation_evidence")
        .select("id,source,event_type,observed_at,content_sha256")
        .eq("workspace_id",workspaceId).eq("case_id",caseRow.id).order("observed_at",{ascending:true});
      if (evidenceReadError) return response(502,{ok:false,error:"Evidências gravadas, mas a leitura de verificação falhou.",code:evidenceReadError.code||"EVIDENCE_READ_FAILED"},origin);
      persisted.push({...caseRow,evidence:storedEvidence||[]});
    }
    return response(200,{ok:true,read_only_analysis:true,workspace_id:workspaceId,window_hours:hours,
      events_considered:(events||[]).length,candidates_found:candidates.length,cases_persisted:persisted.length,
      evidence_chain:"sha256_per_event_snapshot",cases:persisted,
      note:"Correlação exploratória baseada em sinais independentes. Não representa confirmação de incidente ou probabilidade calibrada."},origin);
  } catch (_error) {
    return response(500,{ok:false,error:"Falha interna de correlação; consulte os logs protegidos da Edge Function."},origin);
  }
});