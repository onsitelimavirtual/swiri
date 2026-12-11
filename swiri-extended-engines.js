import { createClient } from "https://esm.sh/@supabase/supabase-js@2.95.0";
import { searchKnowledge, reviewCode } from "./swiri-engine-kernel.js";
const URL="https://xacuawtdrdqjoyxmkykg.supabase.co",KEY="sb_publishable_G_jbQLjCpqVYxSGT4LC7bw_9YBmjZWI";
const sb=createClient(URL,KEY,{auth:{storageKey:"swiri-auth-v1",persistSession:true,autoRefreshToken:true,detectSessionInUrl:true,flowType:"pkce"}});
const $=s=>document.querySelector(s),esc=v=>String(v??"").replace(/[&<>"]/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;"}[c]));
let workspaceId=null,user=null,cache={assets:[],detections:[],incidents:[],events:[]};
function currentWorkspace(){return $("#workspaceSelect")?.value||null;}
async function sessionReady(){const {data,error}=await sb.auth.getSession();if(error)throw error;user=data.session?.user||null;workspaceId=currentWorkspace();return !!user&&!!workspaceId;}
function mount(){
 if($("#swiriExtendedPage"))return;
 const nav=$(".sidebar"),content=$(".content");if(!nav||!content)return;
 const item=document.createElement("div");item.className="nav-item";item.dataset.page="extended";item.innerHTML='<span class="ico">✧</span><span class="label">Inteligência Integrada</span>';nav.append(item);
 const page=document.createElement("section");page.id="swiriExtendedPage";page.className="page";
 page.innerHTML=[
 '<h2 class="page-title">SWIRI — Inteligência Integrada 3.10</h2>',
 '<p class="page-desc">Conhecimento contextual, triagem investigativa, contexto de ativos e revisão local de código/configuração. Assistência heurística e somente leitura, exceto quando o operador decide registrar uma evidência ou proposta.</p>',
 '<div class="grid grid-4" style="margin-bottom:16px">',
 '<div class="card"><h3>Ativos consultados</h3><div class="metric cyan" id="sxAssets">—</div><div class="metric-sub">Workspace atual</div></div>',
 '<div class="card"><h3>Detecções consultadas</h3><div class="metric amber" id="sxDetections">—</div><div class="metric-sub">Amostra limitada a 100</div></div>',
 '<div class="card"><h3>Incidentes consultados</h3><div class="metric" id="sxIncidents">—</div><div class="metric-sub">Amostra limitada a 100</div></div>',
 '<div class="card"><h3>Eventos consultados</h3><div class="metric" id="sxEvents">—</div><div class="metric-sub">Amostra limitada a 100</div></div></div>',
 '<div class="grid grid-2">',
 '<div class="card"><h3>1. Knowledge Retrieval — Agent Deprom adaptado</h3><p class="page-desc">Busca lexical ponderada em coleção local curada. Não é busca semântica nem LLM.</p><div class="field"><label>Consulta</label><input id="sxQuery" maxlength="300" placeholder="Ex.: credencial exposta em integração"></div><button class="btn btn-primary" id="sxSearch">Buscar procedimentos</button><div id="sxKnowledge" style="margin-top:12px" aria-live="polite"></div></div>',
 '<div class="card"><h3>2. Investigation Desk — EDI adaptado</h3><p class="page-desc">Resume sinais do workspace, organiza perguntas e permite registrar snapshot como evidência ou proposta para aprovação humana.</p><div class="field"><label>Detecção</label><select id="sxDetection"><option value="">Selecione uma detecção</option></select></div><div class="field"><label>Hipótese / observação do analista</label><textarea id="sxHypothesis" rows="3" maxlength="2000" placeholder="Registre o que precisa ser verificado; não declare conclusão sem evidência."></textarea></div><div id="sxTriage" class="metric-sub">Carregue o workspace e selecione uma detecção.</div><button class="btn btn-ghost" id="sxSaveEvidence">Registrar snapshot de investigação</button> <button class="btn btn-primary" id="sxProposal">Criar proposta para revisão</button></div>',
 '<div class="card"><h3>3. Asset Context — Inventário adaptado</h3><p class="page-desc">Enriquece a triagem com dados do inventário SWIRI existente, sem importar dados de outros workspaces.</p><div class="field"><label>Ativo</label><select id="sxAsset"><option value="">Selecione um ativo</option></select></div><div id="sxAssetContext" class="metric-sub">Aguardando seleção.</div></div>',
 '<div class="card"><h3>4. Code & Configuration Review — Toolkit adaptado</h3><p class="page-desc">Scanner local de padrões de risco. O conteúdo não é transmitido ao backend.</p><div class="field"><label>Código ou configuração (máx. 50 KB)</label><textarea id="sxCode" rows="8" maxlength="50000" placeholder="Cole um trecho sem senhas, tokens ou dados pessoais."></textarea></div><button class="btn btn-primary" id="sxReview">Executar revisão local</button><div id="sxReviewResult" style="margin-top:12px" aria-live="polite"></div></div>',
 '</div><div class="card" style="margin-top:16px"><h3>Limites e proveniência</h3><p class="page-desc">Coleção contextual local versionada. Resultados são sugestões; não alteram detecções, incidentes, severidade, regras ou ações. Registros são consultados por workspace e sujeitos ao RLS do Supabase. O módulo não oferece upload binário, OCR ou armazenamento documental externo nesta etapa.</p><div id="sxStatus" class="metric-sub" role="status" aria-live="polite">Entre e selecione um workspace para carregar o contexto.</div></div>'
 ].join("");
 content.append(page);
 item.addEventListener("click",()=>{document.querySelectorAll(".nav-item").forEach(n=>n.classList.toggle("active",n===item));document.querySelectorAll(".page").forEach(n=>n.classList.toggle("active",n.id==="swiriExtendedPage"));content.scrollTop=0;void loadContext();});
 $("#sxSearch").onclick=search;$("#sxDetection").onchange=renderTriage;$("#sxAsset").onchange=renderAsset;$("#sxReview").onclick=scan;$("#sxSaveEvidence").onclick=saveEvidence;$("#sxProposal").onclick=createProposal;
 const ws=$("#workspaceSelect");ws?.addEventListener("change",()=>{workspaceId=currentWorkspace();if($("#swiriExtendedPage")?.classList.contains("active"))void loadContext();});
}
async function loadContext(){
 const status=$("#sxStatus");if(!status)return;
 try{
  if(!await sessionReady()){status.textContent="Faça login e selecione um workspace.";return;}
  status.textContent="Consultando registros autorizados do workspace…";
  const [a,d,i,e]=await Promise.all([
   sb.from("swiri_assets").select("id,asset_key,name,asset_type,environment,criticality,internet_exposed,owner_ref,last_seen_at,metadata").eq("workspace_id",workspaceId).order("updated_at",{ascending:false}).limit(100),
   sb.from("swiri_detections").select("id,title,severity,status,risk_score,evidence,first_seen_at,incident_id,telemetry_event_id").eq("workspace_id",workspaceId).order("first_seen_at",{ascending:false}).limit(100),
   sb.from("swiri_incidents").select("id,title,description,source,severity,status,detected_at,metadata").eq("workspace_id",workspaceId).order("detected_at",{ascending:false}).limit(100),
   sb.from("swiri_telemetry_events").select("id,source,event_type,severity,payload,observed_at").eq("workspace_id",workspaceId).order("observed_at",{ascending:false}).limit(100)
  ]);
  for(const r of [a,d,i,e])if(r.error)throw r.error;
  cache={assets:a.data||[],detections:d.data||[],incidents:i.data||[],events:e.data||[]};
  $("#sxAssets").textContent=cache.assets.length;$("#sxDetections").textContent=cache.detections.length;$("#sxIncidents").textContent=cache.incidents.length;$("#sxEvents").textContent=cache.events.length;
  $("#sxDetection").innerHTML='<option value="">Selecione uma detecção</option>'+cache.detections.map(x=>'<option value="'+esc(x.id)+'">'+esc(x.title)+' · '+esc(x.severity)+'</option>').join("");
  $("#sxAsset").innerHTML='<option value="">Selecione um ativo</option>'+cache.assets.map(x=>'<option value="'+esc(x.id)+'">'+esc(x.name||x.asset_key)+'</option>').join("");
  status.textContent="Contexto carregado: "+cache.assets.length+" ativos, "+cache.detections.length+" detecções, "+cache.incidents.length+" incidentes e "+cache.events.length+" eventos. Limite de 100 por conjunto; RLS permanece aplicado.";
 }catch(err){status.textContent="Consulta não concluída: "+(err.message||String(err));}
}
function search(){
 const q=$("#sxQuery").value.trim(),out=$("#sxKnowledge");if(!q){out.textContent="Digite uma consulta.";return;}
 const rows=searchKnowledge(q);out.innerHTML=rows.length?rows.map(x=>'<div class="action-card"><b>'+esc(x.id)+" · "+esc(x.title)+'</b><div class="metric-sub">'+esc(x.category)+" · relevância lexical "+x.score+" · termos: "+esc(x.matched_terms.join(", "))+'</div><p>'+esc(x.guidance)+'</p><div class="metric-sub">Critério de aceitação: '+esc(x.acceptance)+'</div></div>').join(""):"Nenhum procedimento correspondente na coleção local.";
}
function renderTriage(){
 const d=cache.detections.find(x=>x.id===$("#sxDetection").value),out=$("#sxTriage");if(!d){out.textContent="Selecione uma detecção.";return;}
 const evidence=typeof d.evidence==="object"&&d.evidence?JSON.stringify(d.evidence).slice(0,1400):String(d.evidence||"");
 const linked=cache.events.filter(e=>e.id===d.telemetry_event_id);
 const relatedAssets=cache.assets.filter(a=>{const key=String(a.asset_key||"");return key&&evidence.includes(key);});
 out.innerHTML='<b>'+esc(d.title)+'</b><div class="metric-sub">Severidade gravada: '+esc(d.severity)+' · status: '+esc(d.status)+' · score: '+esc(d.risk_score)+' (índice, não probabilidade).</div><div class="metric-sub">Incidente vinculado: '+(d.incident_id?"sim":"não")+' · evento ligado nesta amostra: '+linked.length+'</div><div class="metric-sub">Ativos mencionados na evidência: '+relatedAssets.map(a=>esc(a.name||a.asset_key)).join(", ")+'</div><div class="metric-sub">Perguntas: a origem é confiável? O horário e o ativo foram confirmados? Há evento correlato independente? A evidência contém segredo ou dado pessoal desnecessário? A classificação exige revisão?</div>';
}
function renderAsset(){
 const a=cache.assets.find(x=>x.id===$("#sxAsset").value),out=$("#sxAssetContext");if(!a){out.textContent="Selecione um ativo.";return;}
 out.innerHTML='<b>'+esc(a.name||a.asset_key)+'</b><div class="metric-sub">Chave: '+esc(a.asset_key)+' · tipo: '+esc(a.asset_type)+' · ambiente: '+esc(a.environment)+'</div><div class="metric-sub">Criticidade: '+esc(a.criticality)+' · exposto à internet: '+(a.internet_exposed?"sim":"não")+' · responsável: '+esc(a.owner_ref||"não informado")+'</div><div class="metric-sub">Última observação: '+(a.last_seen_at?new Date(a.last_seen_at).toLocaleString("pt-BR"):"não informada")+'</div><div class="metric-sub">Metadados: '+esc(JSON.stringify(a.metadata||{}).slice(0,600))+'</div>';
}
async function digest(value){const bytes=new TextEncoder().encode(JSON.stringify(value));const hash=await crypto.subtle.digest("SHA-256",bytes);return [...new Uint8Array(hash)].map(x=>x.toString(16).padStart(2,"0")).join("");}
async function saveEvidence(){
 try{if(!await sessionReady())throw Error("Faça login e selecione um workspace.");const d=cache.detections.find(x=>x.id===$("#sxDetection").value);if(!d)throw Error("Selecione uma detecção.");const content={kind:"investigation_snapshot",engine:"SWIRI 3.10.0",detection:{id:d.id,title:d.title,severity:d.severity,status:d.status,risk_score:d.risk_score,evidence:d.evidence},hypothesis:$("#sxHypothesis").value.trim(),questions:["Confirmar origem e integridade da fonte","Validar horário e ativo relacionados","Buscar sinal independente antes de concluir","Revisar minimização de dados e segredos"],captured_at:new Date().toISOString(),note:"Snapshot de apoio; não confirma incidente."};const r=await sb.from("swiri_evidence_records").insert({workspace_id:workspaceId,detection_id:d.id,evidence_type:"investigation_snapshot",source:"swiri-extended-engines",title:"Investigação: "+d.title,content,content_sha256:await digest(content),captured_by:user.id,metadata:{module:"SWIRI 3.10.0",classification:"analyst_review_required"}});if(r.error)throw r.error;$("#sxStatus").textContent="Snapshot registrado no Evidence Vault com SHA-256."; }
 catch(e){$("#sxStatus").textContent="Não foi possível registrar evidência: "+(e.message||String(e));}
}
async function createProposal(){
 try{if(!await sessionReady())throw Error("Faça login e selecione um workspace.");const d=cache.detections.find(x=>x.id===$("#sxDetection").value);if(!d)throw Error("Selecione uma detecção.");const rationale=$("#sxHypothesis").value.trim();if(!rationale)throw Error("Registre uma hipótese/observação antes de propor revisão.");const r=await sb.from("swiri_correction_proposals").insert({workspace_id:workspaceId,detection_id:d.id,title:"Revisão investigativa: "+d.title,rationale,proposed_diff:{kind:"investigation_followup",manual_steps:["Validar origem e integridade da fonte","Confirmar ativo e janela temporal","Buscar evidência independente","Registrar decisão do analista"],automation:"manual_only"},risk_level:d.severity==="critical"||d.severity==="high"?"high":"medium",created_by:user.id,status:"pending_review"});if(r.error)throw r.error;$("#sxStatus").textContent="Proposta criada para revisão humana. Nenhum comando foi executado."; }
 catch(e){$("#sxStatus").textContent="Não foi possível criar proposta: "+(e.message||String(e));}
}
function scan(){
 const out=$("#sxReviewResult"),source=$("#sxCode").value;if(!source.trim()){out.textContent="Cole um trecho para revisar.";return;}
 const result=reviewCode(source);
 out.innerHTML='<div class="metric-sub">'+result.findings.length+' sinal(is) heurístico(s) · '+result.bytes+' bytes · motor '+esc(result.engine)+'</div>'+(result.findings.map(f=>'<div class="action-card"><b>'+esc(f.label)+'</b> <span class="badge '+(f.severity==="high"?"high":f.severity==="medium"?"medium":"low")+'">'+esc(f.severity)+'</span><div class="metric-sub">Linha '+f.line+' · regra '+esc(f.id)+'</div><p>'+esc(f.advice)+'</p></div>').join("")||'<div class="action-card">Nenhum padrão configurado foi identificado. Isso não comprova que o código é seguro.</div>')+'<p class="metric-sub">'+result.limitations.map(esc).join(" ")+'</p>';
}
if(document.readyState==="loading")document.addEventListener("DOMContentLoaded",mount);else mount();
