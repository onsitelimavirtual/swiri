# SWIRI 3.9.2 — Auditoria técnica da 3ª fase
Data: 11/12/2026
Escopo: aderência funcional, suficiência técnica, alternativas compatíveis e prontidão operacional.
Base: inspeção das Edge Functions implantadas no Supabase, README e auditoria de backend 3.9.2. Não foram executados testes de campo em endpoints/hosts reais nem substituídos componentes em produção.

## 1. Parecer executivo
O SWIRI possui arquitetura coerente para operações de segurança: inventário, telemetria, regras, detecções, incidentes, evidências, correlação, análise de dependências, assistente e playbooks. As funções examinadas estão implantadas e ativas. Porém, função ativa não comprova equivalência a EDR, SIEM, SOAR, UEBA ou Digital Twin maduros.
**Parecer:** arquitetura pertinente e tecnicamente promissora; maturidade funcional heterogênea; ainda não homologado como plataforma autônoma de detecção/resposta empresarial. Pode ser apresentado como plataforma de gestão e inteligência operacional de segurança, identificando recursos piloto, exploratórios e manuais.

## 2. Matriz de funções
| Componente | Evidência observada | Limitação/conclusão | Decisão |
|---|---|---|---|
| swiri-api | JWT, validação de workspace/role, incidentes, ações, telemetria e auditoria | Requer testes HTTP multiusuário e de falha | Manter; completar testes de contrato e isolamento |
| swiri-ingest | Token de integração por hash, vínculo com workspace, revogação, ingestão e consulta read-only | Rota results não aplica scopes granulares; detecção-base usa heurística | Manter; impor scopes ou remover/documentar a promessa; rotular scores como heurísticos |
| swiri-analyze | Validação de regras, fixtures e diagnóstico de evidências | Fixtures não comprovam eficácia real | Manter; adicionar amostras reais rotuladas |
| swiri-intelligence | Simulação de indisponibilidade baseada em grafo de dependências | Não é Digital Twin validado nem impacto real | Renomear para Análise de impacto por dependências; enriquecer com CMDB |
| swiri-correlate | Agrupa sinais por entidade e persiste casos/evidências pseudonimizadas | Correlação exploratória não confirma incidente ou causalidade | Manter como caso candidato; adicionar janela temporal, explicabilidade e métricas |
| swiri-assistant | Consulta dados do workspace, monta contexto e tenta modelo primário/fallback | Depende de disponibilidade do modelo e qualidade dos dados | Manter como copiloto; incluir proveniência, abstenção e fallback determinístico |
| swiri-ops | Cria e decide propostas de playbook | execution_mode permanece manual_only; não é SOAR automático | Manter como resposta assistida/manual |
| swiri-public | Contador público, UUID, limite de corpo e rate limit | Função periférica; origem do IP requer teste contra spoofing | Manter isolado; validar cadeia de proxy |
| SWIRI Collector | Agente Windows/Linux descrito como piloto | Sem fila local durável, serviço instalável e homologação real | Não declarar produção; integrar agente maduro ou concluir hardening |

## 3. Substituições e complementos compatíveis
### 3.1 Coleta de endpoint
O collector próprio está em piloto. Recomenda-se preservar a API de ingestão SWIRI e criar adaptadores opcionais para Wazuh Agent/Manager (eventos de endpoint e integridade), osquery (inventário/estado estruturado) e OpenTelemetry Collector (transporte/normalização quando aplicável). O SWIRI continua como camada de gestão, normalização, correlação, evidências e fluxo operacional; não precisa ser substituído por Wazuh.
Critérios: autenticação por integração, escopo mínimo, deduplicação, fila/retry, backpressure, rotação de credencial, timestamps normalizados, testes Windows/Linux e operação offline documentada.
### 3.2 Correlação e detecção
Complementar o motor com regras determinísticas e correlação temporal: entidades pseudonimizadas, janelas configuráveis, sequências, regras explicáveis/versionadas e mapeamento opcional MITRE ATT&CK. Medir precisão, recall, falsos positivos e falsos negativos sobre conjunto rotulado. IA deve explicar/priorizar evidências, nunca inventar sinais ou converter score heurístico em probabilidade.
### 3.3 UEBA
Manter baseline estatístico com estados warming/active e regras robustas. Não substituir por IA comportamental genérica sem conjunto de treino, validação e monitoramento de drift. Documentar amostra mínima, janelas, sazonalidade, explicação e falsos positivos.
### 3.4 Análise de impacto
Renomear a simulação para Análise de impacto e dependências. Enriquecer com CMDB, relações de serviço, criticidade, exposição e dependências verificadas. Exibir cobertura do grafo e relações não verificadas; sem dados, informar evidência insuficiente, não impacto zero como certeza.
### 3.5 Resposta/SOAR
Manter playbooks assistidos com checklist, responsáveis, SLA, evidência de execução e encerramento. Integração futura com ticketing/EDR deve ser adaptador separado, com allowlist, aprovação reforçada, idempotência, timeout, rollback e auditoria. Não habilitar execução remota como substituição rápida.
### 3.6 Assistente
Adotar RAG restrito ao workspace, citações internas por registro/timestamp, separação entre fato/inferência/recomendação, abstenção, fallback para playbooks/base versionada, defesa contra prompt injection e conjunto de avaliação de respostas.

## 4. Correções prioritárias
| Prioridade | Ação | Justificativa |
|---|---|---|
| P0 | Aplicar scopes em results ou remover promessa de escopos granulares | Token atualmente permite leitura do workspace vinculado sem filtragem granular observada |
| P1 | Testar cabeçalhos de IP em swiri-public | Não confiar em x-forwarded-for/cf-connecting-ip sem validar cadeia de proxy |
| P1 | Testes HTTP A/B/C e papéis owner/admin/analyst/viewer | ACL/RLS endurecidos, mas isolamento funcional ainda precisa de prova ponta a ponta |
| P1 | Testar ingestão, revogação, deduplicação e replay | Comprovar fluxo real de integração |
| P1 | Testar correlação com eventos rotulados | Medir precisão e estabilidade do fingerprint |
| P1 | Homologar collector em Windows/Linux | Comprovar retry, recuperação e segurança |
| P2 | Proveniência e abstenção do assistente | Evitar respostas sem evidência |
| P2 | Cobertura do grafo de dependências | Evitar simulação interpretada como impacto comprovado |
| P2 | Reconciliar migrations do repo com Supabase | Garantir reconstrução reprodutível |

## 5. Conformidade e pertinência
- Menor privilégio: migration swiri_acl_owner_transfer_hardening_392 aplicada; verificação encontrou zero privilégios de tabela para anon e zero privilégios excessivos listados para authenticated nas 25 tabelas SWIRI. Defaults globais do schema public permanecem pendentes e não devem ser alterados sem inventário dos demais produtos.
- RLS: habilitado nas 25 tabelas examinadas; políticas ainda precisam de testes com usuários reais.
- Rastreabilidade: auditoria e snapshots de evidência são pertinentes; hash não substitui armazenamento externo imutável e backup testado.
- Resposta segura: manual_only é uma limitação explícita, mas adequada até controles de execução serem comprovados.
- Privacidade: pseudonimização/minimização são positivas; revisar retenção, base legal, direitos, subprocessadores e transferências na avaliação LGPD.
- Referenciais úteis: NIST CSF 2.0, NIST SP 800-61, CIS Controls v8.1 e MITRE ATT&CK como taxonomia. Mapeamento não equivale a certificação ou conformidade formal.

## 6. Alegações comerciais
**Pode afirmar com ressalvas:** plataforma de gestão de operações de segurança; workspaces e segregação de acesso; inventário, regras, telemetria, incidentes e evidências; correlação exploratória; análise de dependências cadastradas; assistente read-only; playbooks assistidos/manual; ingestão autenticada por token.
**Não afirmar ainda:** EDR/antivírus em tempo real; SIEM completo/universal; SOAR com execução automática; Digital Twin validado; UEBA com precisão comprovada; score como probabilidade calibrada; certificação ou conformidade formal ISO/NIST/LGPD/MITRE.

## 7. Plano de homologação
1. Testes de isolamento A/B/C: leitura, escrita, exclusão, exportação, ingestão e endpoints.
2. Matriz de papéis e tentativas negativas.
3. Testes de token: emissão, workspace incorreto, scopes, revogação e replay.
4. Eventos rotulados para regras/correlação/UEBA com métricas.
5. Collector em Windows/Linux, falha de rede e recuperação.
6. Restore de backup, RTO/RPO e trilha de auditoria.
7. Pentest independente, revisão LGPD e teste de carga.
8. Reconciliação de migrations e documentação operacional.

## 8. Conclusão
A decisão técnica recomendada não é substituir indiscriminadamente o núcleo SWIRI. É preservar a plataforma, integrar coletores maduros onde agreguem confiabilidade e transformar capacidades exploratórias em funções com escopo, evidência e métricas claras.
**Status recomendado:** Release Candidate técnico, backend endurecido e arquitetura pertinente; homologação comercial condicionada às provas de isolamento, ingestão real, eficácia de detecção/correlação, collector e recuperação. Não declarar conformidade certificada nem resposta autônoma.
Esta auditoria é avaliação técnica de aderência e maturidade, não certificação independente nem parecer jurídico.