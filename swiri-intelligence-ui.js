import {assessEventQuality,assessRuleCoverage,explainPriority,paretoFrontier,analyzeContext,createResponseDraft} from "./swiri-intelligence-kernel.js";
(function(){
 const $=s=>document.querySelector(s),esc=v=>String(v==null?"":v).replace(/[&<>"]/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;"}[c]));
 const render=v=>'<div class="action-card"><pre class="code" style="white-space:pre-wrap;color:#9bdcff">'+esc(JSON.stringify(v,null,2))+'</pre></div>';
 function run(target,fn){try{$(target).innerHTML=render(fn());}catch(e){$(target).textContent="Não foi possível concluir: "+(e.message||String(e));}}
 function mount(){
  if($("#swiriIntelligencePage"))return;
  const nav=$(".sidebar"),content=$(".content");if(!nav||!content)return;
  const item=document.createElement("div");item.className="nav-item";item.dataset.page="intelligence-quality";item.innerHTML='<span class="ico">◎</span><span class="label">Inteligência & Qualidade</span>';nav.append(item);
  const page=document.createElement("section");page.id="swiriIntelligencePage";page.className="page";
  const keys=["severity","sourceQuality","assetCriticality","evidenceStrength","exposure"],names={severity:"Severidade",sourceQuality:"Qualidade da fonte",assetCriticality:"Criticidade do ativo",evidenceStrength:"Força da evidência",exposure:"Exposição"};
  const fields=keys.map(k=>'<div class="field"><label>'+names[k]+' (0–5)</label><input id="si-'+k+'" type="number" min="0" max="5" step="1"></div>').join("");
  page.innerHTML=
  '<h2 class="page-title">SWIRI 3.11.0 — Inteligência & Qualidade</h2><p class="page-desc">Camada aditiva. Não altera regras, detecções, incidentes ou playbooks.</p>'+
  '<div class="grid grid-2">'+
  '<div class="card"><h3>1. Quality Gate</h3><p class="page-desc">Validação local do contrato mínimo; não substitui schema validation ou RLS.</p><textarea id="siEvent" rows="7" placeholder=\'{"event_type":"github.push","observed_at":"2026-12-11T12:00:00Z","source":"github","workspace_id":"..."}\'></textarea><button class="btn btn-primary" id="siCheckEvent">Validar evento</button><div id="siEventResult" aria-live="polite"></div></div>'+
  '<div class="card"><h3>2. Cobertura estrutural</h3><p class="page-desc">Informe regras habilitadas e tipos de evento; não mede eficácia.</p><label>Regras JSON</label><textarea id="siRules" rows="4" placeholder=\'[{"rule_key":"r1","event_type":"github.push","enabled":true}]\'></textarea><label>Eventos JSON</label><textarea id="siEvents" rows="4" placeholder=\'[{"event_type":"github.push"}]\'></textarea><button class="btn btn-ghost" id="siCoverage">Avaliar cobertura</button><div id="siCoverageResult" aria-live="polite"></div></div>'+
  '<div class="card"><h3>3. Decision Engine</h3><p class="page-desc">Índice heurístico, pesos visíveis; dados ausentes reduzem confiança.</p><div class="grid grid-2">'+fields+'</div><button class="btn btn-primary" id="siPriority">Calcular índice</button><div id="siPriorityResult" aria-live="polite"></div></div>'+
  '<div class="card"><h3>4. Context Engine</h3><p class="page-desc">Identifica conflitos textuais e lacunas; exige revisão humana.</p><label>Descrição</label><textarea id="siDescription" rows="4"></textarea><label>Fonte</label><input id="siSource"><label>Ativo</label><input id="siAsset"><label>Evidência</label><input id="siEvidence"><button class="btn btn-ghost" id="siContext">Analisar contexto</button><div id="siContextResult" aria-live="polite"></div></div>'+
  '<div class="card"><h3>5. Governance — rascunho controlado</h3><p class="page-desc">Somente local; não grava no Supabase nem executa playbooks.</p><label>Título</label><input id="siTitle" maxlength="160"><label>Justificativa</label><textarea id="siWhy" rows="3" maxlength="2000"></textarea><label>Risco</label><select id="siRisk"><option>low</option><option selected>medium</option><option>high</option><option>critical</option></select><button class="btn btn-primary" id="siDraft">Criar rascunho</button><div id="siDraftResult" aria-live="polite"></div></div>'+
  '<div class="card"><h3>6. Comparação Pareto</h3><p class="page-desc">Critérios numéricos: custo, risco residual e tempo. Menor é preferível.</p><textarea id="siOptions" rows="6" placeholder=\'[{"name":"Plano A","cost":3,"risk":2,"time":4},{"name":"Plano B","cost":2,"risk":3,"time":2}]\'></textarea><button class="btn btn-ghost" id="siPareto">Comparar alternativas</button><div id="siParetoResult" aria-live="polite"></div></div></div>'+
  '<div class="card" style="margin-top:16px"><h3>Limites de segurança</h3><p class="page-desc">Camada local determinística. Não altera ingestão, regras, severidade oficial, scores oficiais, incidentes, RLS, tabelas, credenciais ou playbooks. Rascunhos não são aprovações formais. Não use segredos, dados pessoais ou payloads confidenciais. Ausência de achados não demonstra ausência de ameaça.</p></div>';
  content.append(page);
  item.addEventListener("click",()=>{document.querySelectorAll(".nav-item").forEach(n=>n.classList.toggle("active",n===item));document.querySelectorAll(".page").forEach(n=>n.classList.toggle("active",n===page));content.scrollTop=0;});
  $("#siCheckEvent").onclick=()=>run("#siEventResult",()=>assessEventQuality(JSON.parse($("#siEvent").value)));
  $("#siCoverage").onclick=()=>run("#siCoverageResult",()=>assessRuleCoverage({rules:JSON.parse($("#siRules").value),events:JSON.parse($("#siEvents").value)}));
  $("#siPriority").onclick=()=>run("#siPriorityResult",()=>explainPriority(Object.fromEntries(keys.map(k=>[k,$("#si-"+k).value===""?null:Number($("#si-"+k).value)]))));
  $("#siContext").onclick=()=>run("#siContextResult",()=>analyzeContext({description:$("#siDescription").value,source:$("#siSource").value,asset:$("#siAsset").value,evidence:$("#siEvidence").value}));
  $("#siDraft").onclick=()=>run("#siDraftResult",()=>createResponseDraft({title:$("#siTitle").value,rationale:$("#siWhy").value,risk:$("#siRisk").value}));
  $("#siPareto").onclick=()=>run("#siParetoResult",()=>({nonDominated:paretoFrontier(JSON.parse($("#siOptions").value),["cost","risk","time"]),note:"Menores valores são preferíveis nos três critérios."}));
 }
 if(document.readyState==="loading")document.addEventListener("DOMContentLoaded",mount,{once:true});else mount();
})();