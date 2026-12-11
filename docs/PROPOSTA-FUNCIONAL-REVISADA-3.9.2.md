# SWIRI — Proposta funcional revisada (pós-auditoria 3.9.2)
Data: 11/12/2026
Versão de referência: 3.9.2
Objetivo: ajustar a proposta do produto às capacidades tecnicamente demonstráveis, retirando promessas impossíveis, prematuras ou ainda sem validação.

## 1. Decisão de produto
**Definição revisada:** SWIRI é uma plataforma de gestão e inteligência operacional de segurança cibernética, orientada a evidências, que centraliza inventário de ativos, ingestão autenticada de eventos, regras determinísticas, triagem de detecções, gestão de incidentes, correlação exploratória, recomendações assistidas e trilhas de auditoria.
Não posicionar o SWIRI, nesta fase, como EDR, SIEM universal, SOAR autônomo, UEBA de precisão comprovada ou Digital Twin completo. Essas categorias exigem cobertura, agentes, telemetria, validação e operação que ainda não foram demonstradas.

## 2. Proposta funcional revisada
| Domínio | Função oficial | O que entrega | Limite explícito |
|---|---|---|---|
| Governança | Workspaces, usuários e papéis | Separação lógica por workspace e perfis owner/admin/analyst/viewer | Isolamento precisa de homologação autenticada multi-conta para ser declarado validado |
| Ativos | Inventário e criticidade | Cadastro, classificação, exposição e relações informadas | Não é descoberta automática universal de ativos |
| Integrações | Gestão de conectores e credenciais | Provisionar/revogar tokens e receber eventos autenticados | Cada conector depende de schema, escopo e teste ponta a ponta |
| Telemetria | Ingestão e normalização | Receber eventos de fontes integradas, validar e deduplicar | Não coleta tudo sozinho; cobertura é por fonte homologada |
| Detecção | Regras determinísticas | Avaliar eventos contra condições versionadas e gerar detecções | Sem alegação de detecção de ameaças não cobertas pelas regras/fontes |
| Evidências | Registro e integridade | Relacionar detecção, evento, regra e snapshot/hash | Hash não substitui armazenamento WORM/imutável externo nem backup |
| Incidentes | Gestão de investigação | Criar, classificar, acompanhar e auditar incidentes | Não equivale a resposta automática ou investigação forense completa |
| Correlação | Casos candidatos multissinal | Agrupar sinais por entidades e evidências disponíveis | Resultado é hipótese de correlação, não causalidade nem incidente confirmado |
| Análise de impacto | Dependências e criticidade | Simular indisponibilidade a partir de relações cadastradas | Substitui a denominação Digital Twin até haver CMDB e validação de grafo |
| Comportamento | Baseline estatística assistida | Exibir estado de maturidade e desvios quando há amostra suficiente | UEBA Lite/experimental; não vender como detecção comportamental calibrada |
| Assistente | Copiloto read-only | Consultar contexto do workspace e resumir evidências | Não toma decisão, não substitui analista e deve abster-se sem evidência |
| Operações | Playbooks assistidos | Propor procedimentos, aprovações, responsáveis e evidências manuais | Execução sempre manual; não é SOAR automatizado |
| Qualidade | QA e prontidão por evidência | Distinguir aprovado, falho e bloqueado | QA aprovado não equivale a certificação nem prova eficácia contra ataques |

## 3. Funções retiradas ou renomeadas
1. **Digital Twin → Análise de impacto e dependências.** O mecanismo atual simula caminhos sobre relações cadastradas; não mantém sincronização contínua e validada de um ambiente real.
2. **SOAR/execução automática → Playbooks assistidos.** O backend usa `manual_only`; aprovar não executa comandos externos.
3. **UEBA avançado → Baseline comportamental experimental.** Sem dados suficientes, perfis permanecem warming/stale e não podem gerar alegações de precisão.
4. **Detecção inteligente/preditiva → Detecção por regras e correlação exploratória.** Os scores atuais são índices de priorização/heurísticas e não probabilidades calibradas.
5. **Collector universal → Integrações de telemetria homologadas.** O agente próprio permanece piloto. Adaptadores para Wazuh, osquery ou OpenTelemetry são opções técnicas a implementar e validar, não recursos já entregues.
6. **Conformidade automática → Mapeamento de controles e evidências.** Referenciais ajudam a organizar controles, mas não certificam conformidade ISO/NIST/LGPD.

## 4. Arquitetura-alvo pragmática
- Interface SWIRI: console, workspaces, inventário, regras, incidentes, evidências, QA e relatórios.
- Backend de confiança: Supabase Auth, PostgreSQL, RLS, Edge Functions, ACL mínima e auditoria.
- Camada de ingestão: adaptadores por fonte; token por integração; validação de schema, escopo, rate limit, deduplicação e fila/retry.
- Motor determinístico: regras versionadas, normalização, severidade nativa separada de prioridade operacional, evidência reproduzível.
- Camada analítica: correlação temporal explicável, baseline comportamental com critérios de amostra e grafo de dependências com proveniência.
- Assistente: RAG limitado ao workspace, fonte por afirmação, distinção fato/inferência/recomendação e abstenção.
- Resposta: workflow humano com aprovações e evidência de execução; integrações externas somente por adaptadores separados e com controles de risco.

## 5. Estratégia de coleta
Priorizar adaptadores opcionais para ferramentas estabelecidas em vez de prometer um agente universal próprio. Wazuh pode fornecer eventos de endpoint/segurança; osquery pode fornecer inventário/estado; OpenTelemetry Collector pode transportar sinais compatíveis. A integração de cada ferramenta exige contrato de dados, autenticação, teste positivo/negativo, monitoramento e documentação. A presença dessas ferramentas não deve ser anunciada até a implementação e homologação efetivas.

## 6. Requisitos mínimos para declarar cada capacidade validada
| Capacidade | Evidência mínima de aceite |
|---|---|
| Multi-tenant | Três usuários/workspaces reais; testes positivos e negativos de leitura/escrita em API, RLS e Edge Functions |
| Integração | Emissão, uso, escopo, revogação, replay, limite, deduplicação e evento ponta a ponta |
| Detecção | Conjunto rotulado positivo/negativo por fonte e regra; métricas de precisão/recall e revisão humana |
| Correlação | Casos esperados e não esperados, janela temporal, explicação dos sinais e avaliação de falsos agrupamentos |
| Baseline | Amostra mínima, estabilidade temporal, drift, falso positivo e comparação com referência |
| Assistente | Perguntas de referência, citações internas, abstenção, teste de prompt injection e isolamento por workspace |
| Análise de impacto | Proveniência de cada dependência, cobertura do grafo e validação por responsável do ativo |
| Playbooks | Aprovação, execução manual registrada, evidência, reversibilidade e encerramento |
| Recuperação | Backup externo, restauração demonstrada, RTO/RPO e trilha íntegra |

## 7. Roadmap revisado
### Etapa A — confiabilidade do núcleo (bloqueadora)
- Executar testes reais A/B/C e matriz de papéis.
- Resolver/documentar scopes da integração results.
- Validar token, revogação, deduplicação, rate limit e trilha.
- Reconciliar migrations do repositório com histórico do banco.
- Validar cabeçalhos de IP no endpoint público.
- Configurar MFA e proteção contra senhas comprometidas com plano de impacto para o Supabase compartilhado.
### Etapa B — evidência operacional
- Homologar ao menos uma fonte externa ponta a ponta.
- Criar conjunto controlado de eventos benignos e de segurança autorizados.
- Medir regras, falsos positivos/negativos, latência e qualidade de evidência.
- Validar correlação e baseline com dados rotulados.
### Etapa C — integração e continuidade
- Entregar adaptador de coletor escolhido e testar Windows/Linux quando aplicável.
- Implementar fila/retry e recuperação de falhas.
- Executar restore, RTO/RPO, teste de carga e pentest independente.
### Etapa D — comercialização limitada
- Publicar catálogo de fontes efetivamente homologadas, limites, SLA, retenção e responsabilidades.
- Comercializar inicialmente como plataforma de gestão/triagem e inteligência operacional assistida, não como proteção autônoma.
- Expandir somente mediante evidência e aprovação de QA.

## 8. Modelo de apresentação comercial
**Descrição recomendada:** “SWIRI é uma plataforma de operações de segurança que reúne ativos, eventos de fontes integradas, regras de detecção, evidências, incidentes e playbooks assistidos em um ambiente multi-workspace. A análise e a correlação apoiam a triagem humana; a cobertura depende das fontes configuradas e homologadas.”
Informar expressamente: fontes homologadas; frequência/latência de ingestão; limites de retenção; funcionalidades experimentais; execução manual; dependência de serviços de terceiros; disponibilidade e suporte contratados.

## 9. Critérios de decisão
- Se não houver fonte real, apresentar a função como configurável/pendente, não operacional.
- Se o algoritmo for heurístico, exibir score como prioridade e explicar a fórmula, não como probabilidade.
- Se depender de cadastro manual, não chamar de descoberta automática.
- Se for simulação, rotular como cenário hipotético.
- Se exigir intervenção humana, não chamar de automação.
- Se não houver auditoria externa, não declarar certificação ou conformidade formal.
- Se os testes estiverem bloqueados, não converter bloqueio em aprovação por redução de critério.

## 10. Parecer final
A proposta original deve ser reposicionada para um produto mais estreito, verificável e comercialmente defensável. O valor central do SWIRI está na consolidação operacional, rastreabilidade, análise de evidências e apoio à decisão humana. Capacidades de EDR, SIEM universal, SOAR autônomo, UEBA maduro e Digital Twin devem permanecer fora das promessas comerciais até que existam integrações, dados, métricas e testes suficientes.
**Estado recomendado:** proposta funcional revisada aprovada como direção de produto; implementação e homologação por etapas. A revisão documental não significa que todas as mudanças de nomenclatura/interface já foram aplicadas no código.