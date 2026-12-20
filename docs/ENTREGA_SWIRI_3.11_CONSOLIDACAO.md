# SWIRI 3.11 — consolidação de escopo e estado de entrega

**Data da verificação:** 20/12/2026  
**Branch de documentação:** `delivery/swiri-3.11-scope-cleanup`  
**Base:** `portfoliolimavirtual` — commit `4aa00514155c8ad846b3561b2f9e89cbbf5b74e5`  
**Projeto Supabase verificado:** Lima Redator (`xacuawtdrdqjoyxmkykg`), compartilhado com outros produtos.

## 1. Decisão de escopo

A entrega do SWIRI deve ser apresentada como plataforma de gestão, triagem e inteligência operacional assistida. Não anunciar como EDR, SIEM universal, SOAR autônomo, MDR, prevenção garantida ou serviço de resposta gerenciada.

O núcleo funcional mantido é:
- autenticação Supabase e seleção de workspace;
- autorização por proprietário/membro e segregação por workspace com RLS;
- cadastro de ativos, integrações e regras;
- ingestão autenticada de telemetria;
- análise determinística e detecções;
- evidências, correlação e registros de investigação;
- playbooks e propostas com aprovação humana;
- Assistente SWIRI somente leitura;
- UEBA 2.0 com maturidade explícita;
- histórico de QA, auditoria e relatórios.

## 2. Verificações realizadas

### Repositório e entrega contínua
- Repositório: `onsitelimavirtual/swiri`.
- Branch de produção: `portfoliolimavirtual`.
- PR #7 (UEBA 2.0 e confiabilidade) e PR #8 (consistência do QA/relatório) estão mesclados.
- A execução agendada do Security Scanner no commit `4aa00514155c8ad846b3561b2f9e89cbbf5b74e5` concluiu com sucesso em 15/12/2026.
- PR #4 foi encerrado como substituído pela consolidação posterior da sessão Supabase.
- PR #5 foi encerrado sem merge: camada local experimental, não integrada e fora do escopo mínimo da entrega. Branch e histórico foram preservados.

### Supabase
- Projeto está ativo e saudável.
- Edge Functions SWIRI observadas como ativas: `swiri-api`, `swiri-ingest`, `swiri-analyze`, `swiri-intelligence`, `swiri-correlate`, `swiri-ops`, `swiri-assistant` e `swiri-public`.
- Versões observadas: API 9; ingest 22; analyze 20; intelligence 14; correlate 1; ops 12; assistant 15; public 9.
- A migration `20261212001912_swiri_ueba_2_0_maturity` consta no histórico remoto como aplicada.
- A função `swiri-intelligence` está ativa (versão 14); a `swiri-assistant` está ativa (versão 15).
- A consulta agregada encontrou 5 workspaces, 257 eventos de telemetria, 2 perfis comportamentais, 0 snapshots de histórico, 0 incidentes, 1 detecção, 3 ativos, 9 integrações, 35 regras e 20 playbooks. São contagens do banco compartilhado no momento da consulta, não uma certificação de eficácia.
- O workspace com maior volume observado tem 256 eventos, 1 integração ativa, 11 regras habilitadas, 0 detecções, 1 perfil e 0 perfis maduros. Outro workspace contém 1 evento, 2 integrações ativas, 6 regras habilitadas e 1 detecção. Os demais têm volumes distintos.
- Não usar matrículas de teste suspensas como métrica de falha ou adoção.

## 3. Componentes mantidos com limites explícitos

| Componente | Decisão de entrega |
|---|---|
| Assistente IA | Manter como consulta read-only; depende de chave Gemini válida, limites do provedor e autorização do workspace. Não prometer disponibilidade ininterrupta. |
| UEBA 2.0 | Manter implementada; score só é liberado quando o perfil cumpre os critérios de maturidade. Perfis atuais não maduros devem aparecer como aquecimento/insuficiência de amostra, não como falha do motor. |
| Correlação | Manter como correlação exploratória baseada em evidências; não afirmar causalidade nem identidade confirmada por igualdade textual. |
| Playbooks | Manter em modo assistido/manual; aprovação registra decisão, não executa comandos externos. |
| Collector | Manter apenas como adaptador/piloto de referência. Não apresentar como agente universal instalado, daemon multiplataforma, fila durável, atualização assinada ou anti-tamper. |
| Relatórios | Limitar conclusões aos registros efetivamente carregados e às fontes disponíveis no workspace. |
| Security Scanner | Manter workflow; resultado verde é evidência do scanner naquele commit/execução, não pentest nem garantia de ausência de vulnerabilidades. |

## 4. Pendências externas que não podem ser resolvidas apenas por alteração no repositório

Estas atividades exigem acesso, evidência ou decisão operacional. Não devem ser simuladas, removidas dos relatórios ou convertidas em aprovações artificiais:
1. Teste negativo multiusuário/multi-workspace com contas reais distintas, incluindo tentativa de acesso cruzado.
2. Teste ponta a ponta do fluxo fonte → ingestão → evento → regra → detecção → evidência → relatório com integração autorizada.
3. Verificação funcional do Assistente em navegador autenticado, inclusive resposta do Gemini e reprodução/encerramento do 403 reportado anteriormente.
4. Pentest independente e reteste.
5. Teste real de backup e restauração em projeto isolado; medição de RPO/RTO.
6. Revisão de MFA e ativação da proteção contra senhas vazadas no projeto Supabase compartilhado, após avaliação de impacto para todos os aplicativos.
7. Revisão jurídica/operacional de LGPD, retenção, suboperadores, contrato, suporte e SLA.

Os itens acima são gates de validação de produção/comercialização, não módulos de software ausentes. Nenhuma alteração no banco compartilhado, Auth global ou Edge Functions foi executada nesta consolidação.

## 5. Alertas do Supabase compartilhado

O Security Advisor registrou:
- proteção contra senhas vazadas desabilitada;
- opções de MFA insuficientes;
- alertas de performance/RLS em tabelas de outros produtos no mesmo projeto;
- duas tabelas com RLS sem políticas, uma delas pertencente a outro produto.

Esses achados não devem ser corrigidos em lote nesta entrega: o projeto é compartilhado e mudanças globais podem afetar Lima Virtual, NAVI e outros sistemas. A correção deve ser segmentada, com análise de impacto e autorização própria.

## 6. Itens deliberadamente fora do release

- Camada experimental local Intelligence & Quality Layer do PR #5: não integrada, encerrada sem merge.
- Collector universal com instalador, daemon, fila durável, assinatura e anti-tamper: não incluído; manter descrição de piloto.
- Execução automática de playbooks: não incluída; manter aprovação humana e execução manual.
- Classificação de ameaça por score UEBA como probabilidade: não suportada; score é desvio de frequência e só existe com baseline madura.
- Qualquer promessa de cobertura universal, prevenção garantida, disponibilidade/SLA ou certificação: não suportada sem evidência adicional.

## 7. Conclusão de entrega

A estrutura de software 3.11 contém os serviços centrais descritos e a evolução UEBA 2.0 está presente no Supabase remoto. Os PRs obsoletos/experimentais foram encerrados para limpar o backlog. O escopo do produto fica delimitado para evitar promessas incompatíveis com as capacidades verificadas.

**Status técnico:** base de software consolidada e serviços SWIRI ativos.  
**Status de homologação operacional integral:** não certificada por esta verificação.  
**Status de prontidão comercial irrestrita:** não aprovado; depende dos gates externos da seção 4.

Esta distinção preserva a funcionalidade prevista e evita declarar como concluído aquilo que exige teste real, acesso administrativo global, terceiro independente ou evidência operacional.
