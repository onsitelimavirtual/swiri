// SWIRI 3.11.0 additive deterministic quality and decision functions.
const REQUIRED=["event_type","observed_at","source"];
const SENSITIVE=/(password|passwd|secret|token|api[_-]?key|authorization|cookie)/i;
export function assessEventQuality(event){
 const issues=[],warnings=[];
 if(!event||typeof event!=="object"||Array.isArray(event))return {status:"blocked",score:0,issues:["O registro deve ser um objeto JSON."],warnings,safeToAnalyze:false};
 for(const k of REQUIRED)if(event[k]===undefined||event[k]===null||event[k]==="")issues.push("Campo obrigatório ausente: "+k);
 if(event.observed_at&&Number.isNaN(Date.parse(event.observed_at)))issues.push("observed_at não é uma data reconhecida.");
 if(event.payload!==undefined&&(event.payload===null||typeof event.payload!=="object"))warnings.push("payload não é um objeto estruturado.");
 if(event.workspace_id===undefined)warnings.push("workspace_id não informado; isolamento precisa ser confirmado no backend.");
 const raw=JSON.stringify(event);
 if(raw.length>256000)issues.push("Registro excede o limite local de 256 KB.");
 if(SENSITIVE.test(raw))warnings.push("Possível campo sensível; minimizar e mascarar antes de compartilhar.");
 const score=Math.max(0,100-issues.length*30-warnings.length*10);
 return {status:issues.length?"blocked":warnings.length?"warning":"pass",score,issues,warnings,safeToAnalyze:issues.length===0};
}
export function assessRuleCoverage({rules=[],events=[]}={}){
 const active=rules.filter(r=>r&&r.enabled===true),types=[...new Set(events.map(e=>e&&e.event_type).filter(Boolean))];
 const unmatched=types.filter(t=>!active.some(r=>r.event_type===t));
 const noSample=active.filter(r=>!events.some(e=>e&&e.event_type===r.event_type)).map(r=>r.rule_key||r.id||"regra-sem-id");
 return {activeRules:active.length,eventTypes:types.length,unmatchedEventTypes:unmatched,rulesWithoutSample:noSample,status:unmatched.length||noSample.length?"warning":active.length?"pass":"blocked",note:"Cobertura estrutural não mede eficácia de detecção; exige fixtures e eventos reais rotulados."};
}
export function explainPriority(factors={}){
 const weights={severity:.30,sourceQuality:.20,assetCriticality:.20,evidenceStrength:.20,exposure:.10};
 const norm=v=>Math.max(0,Math.min(5,Number(v)||0))/5;
 const parts=Object.entries(weights).map(([key,weight])=>({key,weight,value:norm(factors[key]),contribution:Number((norm(factors[key])*weight*100).toFixed(2))}));
 const score=Number(parts.reduce((s,p)=>s+p.contribution,0).toFixed(2));
 const missing=Object.keys(weights).filter(k=>factors[k]===undefined||factors[k]===null||factors[k]==="");
 return {score,band:score>=80?"high":score>=55?"medium":"low",parts,missing,confidence:missing.length?"incomplete":"complete",disclaimer:"Índice heurístico, não probabilidade de ataque nem severidade oficial."};
}
export function paretoFrontier(options=[],dimensions=[]){
 if(!Array.isArray(options)||!Array.isArray(dimensions)||!dimensions.length)return [];
 const valid=options.filter(o=>o&&dimensions.every(d=>Number.isFinite(Number(o[d]))));
 return valid.filter(a=>!valid.some(b=>b!==a&&dimensions.every(d=>Number(b[d])<=Number(a[d]))&&dimensions.some(d=>Number(b[d])<Number(a[d]))));
}
export function analyzeContext(input={}){
 const s=String(input.description||"").toLowerCase(),conflicts=[],questions=[];
 if(/sem autentica[cç][aã]o/.test(s)&&/admin|privileg|altera[cç][aã]o/.test(s))conflicts.push("Ausência de autenticação combinada com operação privilegiada.");
 if(/bloqueio autom[aá]tico|isolamento autom[aá]tico/.test(s)&&/aprova[cç][aã]o humana|manual/.test(s))conflicts.push("Conflito entre execução automática e aprovação manual.");
 if(!input.source)questions.push("Qual é a fonte e como sua integridade será verificada?");
 if(!input.asset)questions.push("Qual ativo ou serviço está relacionado?");
 if(!input.evidence)questions.push("Qual evidência sustenta a hipótese?");
 return {status:conflicts.length?"warning":"review",conflicts,questions,requiresHumanReview:true};
}
export function createResponseDraft({title="",rationale="",risk="medium"}={}){
 if(!String(title).trim()||!String(rationale).trim())throw new Error("Título e justificativa são obrigatórios.");
 if(!["low","medium","high","critical"].includes(risk))throw new Error("Nível de risco inválido.");
 return {id:"draft-"+Date.now()+"-"+Math.random().toString(36).slice(2,8),title:String(title).trim(),rationale:String(rationale).trim(),risk,status:"pending_human_review",automation:"manual_only",createdAt:new Date().toISOString(),executionEnabled:false,warning:"Rascunho local; não executa comandos nem substitui aprovação no backend."};
}