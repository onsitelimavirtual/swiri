// SWIRI 3.10.0 deterministic contextual retrieval and local code review.
export const KNOWLEDGE = [
{id:"K024",category:"Evidências",title:"Proveniência de evidências",aliases:["evidencia","documento","fonte","origem","auditoria"],guidance:"Registre origem, data e transformação de cada evidência; o registro não comprova autenticidade.",acceptance:"Toda conclusão aponta para dado verificável e sua fonte."},
{id:"K025",category:"Segurança",title:"Proteção contra injeção",aliases:["xss","script","html","injecao","sql"],guidance:"Valide entradas, codifique saídas e não execute conteúdo recebido em contexto privilegiado.",acceptance:"Conteúdo não confiável não executa código na interface principal."},
{id:"K026",category:"Segurança",title:"Controle de acesso",aliases:["login","autenticacao","senha","usuario","permissao"],guidance:"A autorização de dados protegidos deve ser aplicada no backend e limitada ao workspace.",acceptance:"Usuário sem permissão não obtém dados por requisição direta."},
{id:"K027",category:"Segurança",title:"Gestão de segredos",aliases:["token","credencial","api","key","chave"],guidance:"Mantenha credenciais no ambiente seguro do servidor; nunca em HTML público ou logs.",acceptance:"Artefatos publicados não contêm segredos reais."},
{id:"K029",category:"Segurança",title:"TLS e transporte",aliases:["https","tls","nuvem","online","rede"],guidance:"Transmita dados sensíveis somente por canal protegido e endpoint confiável.",acceptance:"Rejeitar envio a endpoint remoto não confiável."},
{id:"K030",category:"Segurança",title:"Logs sem segredos",aliases:["log","auditoria","rastros","monitoramento"],guidance:"Registre eventos úteis sem expor senhas, tokens ou dados pessoais desnecessários.",acceptance:"Revisar logs após cenários de erro."},
{id:"K031",category:"Governança",title:"Privilégio mínimo",aliases:["perfil","permissoes","administrador","admin","papel"],guidance:"Conceda apenas permissões necessárias a cada papel e componente.",acceptance:"Ação superior ao perfil é negada no backend."},
{id:"K033",category:"Privacidade",title:"Minimização de dados",aliases:["lgpd","dado","pessoal","cadastro","cpf","telefone"],guidance:"Colete somente dados necessários à finalidade operacional e justifique cada campo pessoal.",acceptance:"Cada campo pessoal tem finalidade documentada."},
{id:"K036",category:"Privacidade",title:"IA e dados confidenciais",aliases:["ia","prompt","envio","dados","sensivel","sigilo","nuvem"],guidance:"Revise conteúdo e exija autorização antes de usar serviço remoto; não envie segredos.",acceptance:"Nenhum envio externo ocorre sem ação explícita do usuário."},
{id:"K061",category:"Integração",title:"Contrato de API",aliases:["api","endpoint","json","integracao","webhook"],guidance:"Documente esquema de entrada, saída, erros e autenticação; não presuma serviço ativo.",acceptance:"Validar amostras contra contrato definido."},
{id:"K071",category:"Governança de IA",title:"Avaliação de qualidade",aliases:["alucinacao","precisao","completude","avaliacao","modelo"],guidance:"Compare saídas com casos conhecidos, rubrica explícita e revisão humana.",acceptance:"Registre amostra, critérios e falhas observadas."},
{id:"K074",category:"Governança",title:"Auditoria responsável",aliases:["auditoria","contrato","sla","evidencias","conclusao"],guidance:"Separe regra, evidência, cálculo e conclusão sujeita à validação.",acceptance:"Cada conclusão aponta para fonte e evidência existente."},
{id:"K075",category:"Governança",title:"Validação humana",aliases:["decisao","sensivel","saude","contratos","aprovacao"],guidance:"Preserve decisão humana em decisões regulatórias, sensíveis ou de impacto.",acceptance:"Sugestão não é apresentada como aprovação automática."},
{id:"K078",category:"Governança",title:"Limites de promessa comercial",aliases:["produto","licenca","valor","mercado","garantia"],guidance:"Diferencie funções testadas, experimentais e dependentes de serviços externos.",acceptance:"Material comercial descreve somente capacidades comprovadas."},
{id:"K080",category:"Segurança",title:"Revisão automatizada",aliases:["lint","analise","codigo","sast","scanner"],guidance:"Use análise estática como triagem e revisão humana; achado heurístico não é defeito confirmado.",acceptance:"Relatório separa sinal heurístico de vulnerabilidade confirmada."}
];
const STOP=new Set(["para","com","uma","que","dos","das","por","the","and","from","this","that","sobre","como","contra","esta","mais","sem","nos","nas","pelo","pela"]);
export function tokenize(value=""){return String(value).normalize("NFD").replace(/[\u0300-\u036f]/g,"").toLowerCase().match(/[a-z0-9_]{2,}/g)?.filter(t=>!STOP.has(t))||[];}
export function searchKnowledge(query,limit=6){
 const q=tokenize(query);if(!q.length)return [];
 const docs=KNOWLEDGE.map(item=>({item,tokens:tokenize([item.title,item.category,...item.aliases,item.guidance,item.acceptance].join(" "))}));
 const df=new Map();for(const term of new Set(q))df.set(term,docs.filter(d=>d.tokens.includes(term)).length);
 const N=docs.length;
 return docs.map(({item,tokens})=>{const f=new Map();tokens.forEach(t=>f.set(t,(f.get(t)||0)+1));let score=0;
  for(const term of q){const n=f.get(term)||0;if(n)score+=(1+Math.log(n))*Math.log(1+(N-(df.get(term)||0)+0.5)/((df.get(term)||0)+0.5));}
  return {...item,score:Number(score.toFixed(3)),matched_terms:q.filter(t=>f.has(t))};
 }).filter(x=>x.score>0).sort((a,b)=>b.score-a.score||a.id.localeCompare(b.id)).slice(0,Math.max(1,Math.min(10,limit)));
}
const RULES=[
{id:"secret-literal",severity:"high",label:"Possível segredo literal",rx:/(?:api[_-]?key|token|senha|password|secret|chave)[\s'"-]*[:=][\s'"-]*['"][^'"\n]{8,}['"]/i,advice:"Remova a credencial, revogue-a se for real e use secret manager/backend."},
{id:"dynamic-code",severity:"high",label:"Execução dinâmica",rx:/\b(?:eval|new\s+Function)\s*\(/,advice:"Evite executar texto como código; use parsing e validação explícita."},
{id:"unsafe-html",severity:"medium",label:"Inserção dinâmica de HTML",rx:/\.innerHTML\s*=|document\.write\s*\(/i,advice:"Prefira textContent ou sanitização contextual robusta para conteúdo não confiável."},
{id:"sql-concat",severity:"high",label:"Possível SQL por concatenação",rx:/(?:SELECT|INSERT|UPDATE|DELETE)[\s\S]{0,120}(?:\+\s*[a-z_$]|\$\{)/i,advice:"Use consultas parametrizadas e privilégios mínimos."},
{id:"shell-exec",severity:"high",label:"Execução de comando",rx:/\b(?:exec|execSync|spawn|child_process\.exec)\s*\(/i,advice:"Valide allowlist de comandos e argumentos; evite shell com entrada do usuário."},
{id:"debug-output",severity:"low",label:"Saída de depuração",rx:/\bconsole\.(?:log|debug)\s*\(/,advice:"Revise se a saída expõe dados operacionais, identificadores ou segredos."},
{id:"todo",severity:"info",label:"Pendência explícita",rx:/\bTODO\b|\bFIXME\b/,advice:"Verifique se a pendência afeta o caminho de produção."}
];
export function reviewCode(source=""){
 const original=String(source),code=original.slice(0,50000),findings=[];
 for(const rule of RULES){const m=rule.rx.exec(code);if(m)findings.push({id:rule.id,severity:rule.severity,label:rule.label,line:code.slice(0,m.index).split("\n").length,advice:rule.advice,match:m[0].slice(0,100)});}
 return {findings,bytes:new TextEncoder().encode(code).length,truncated:original.length>50000,engine:"SWIRI heuristic static review 1.0",limitations:["Análise por padrões textuais; não usa AST, fluxo de dados ou análise de dependências.","Pode gerar falsos positivos e falsos negativos.","Não é SAST completo, pentest, detecção de ameaça ou aprovação para produção.","O código é analisado localmente nesta página e não é enviado a um modelo externo."]};
}
