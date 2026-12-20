# SWIRI 3.11 — consolidação de escopo e estado de entrega

**Data de atualização:** 20/12/2026  
**Branch de produção:** `portfoliolimavirtual`  
**Projeto Supabase verificado:** Lima Redator (`xacuawtdrdqjoyxmkykg`), compartilhado com outros produtos.

## 1. Escopo de entrega

O SWIRI é uma plataforma de gestão, triagem e inteligência operacional assistida. Não deve ser anunciado como EDR, SIEM universal, SOAR autônomo, MDR, prevenção garantida ou serviço de resposta gerenciada.

Núcleo funcional mantido:
- autenticação Supabase, seleção e autorização de workspace;
- segregação por workspace com RLS;
- cadastro de ativos, integrações e regras;
- ingestão autenticada de telemetria;
- análise determinística e detecções;
- evidências, correlação e investigação;
- playbooks e propostas com aprovação humana;
- Assistente SWIRI somente leitura;
- inteligência local e UEBA 2.0 com maturidade explícita;
- QA, auditoria e relatórios.

## 2. Evidências técnicas observadas

### Repositório
- Repositório: `onsitelimavirtual/swiri`.
- Branch de produção: `portfoliolimavirtual`.
- PR #7 (UEBA 2.0 e confiabilidade) e PR #8 (consistência do QA/relatório) mesclados.
- Security Scanner executado com sucesso no commit `4aa00514155c8ad846b3561b2f9e89cbbf5b74e5`, em 15/12/2026.
- PR #4 encerrado como substituído pela consolidação posterior da sessão Supabase.
- PR #5 encerrado sem merge: camada local experimental, não integrada e fora do escopo mínimo. Branch e histórico preservados.
- PR #9 mesclado: consolidação documental do escopo e estado de entrega.

### Supabase
- Projeto ativo.
- Edge Functions SWIRI observadas ativas: `swiri-api`, `swiri-ingest`, `swiri-analyze`, `swiri-intelligence`, `swiri-correlate`, `swiri-ops`, `swiri-assistant` e `swiri-public`.
- Versões observadas: API 9; ingest 22; analyze 20; intelligence 14; correlate 1; ops 12; assistant 15; public 9.
- Migration `20261212001912_swiri_ueba_2_0_maturity` consta como aplicada.
- Consulta agregada: 5 workspaces, 257 eventos de telemetria, 2 perfis comportamentais, 0 snapshots de histórico, 0 incidentes, 1 detecção, 3 ativos, 9 integrações, 35 regras e 20 playbooks. Banco compartilhado; contagens pontuais, não prova isolada de eficácia.
- Não usar matrículas de teste suspensas como métrica de falha ou adoção.

## 3. Validação operacional informada pelo responsável

Em 20/12/2026, o responsável pelo projeto confirmou:
- acesso ao ambiente real: OK;
- inteligência local: funcionando;
- testes realizados: OK.

Essas confirmações atualizam o estado operacional reportado e retiram os testes de acesso real, inteligência local e testes funcionais gerais da lista de pendências declaradas. Não atribuir a esta verificação independente a execução desses testes nem inferir cobertura de cenários não especificados.

## 4. Limites funcionais mantidos

| Componente | Escopo |
|---|---|
| Assistente IA | Consulta read-only; depende de chave Gemini válida, limites do provedor e autorização do workspace. |
| Inteligência local / UEBA 2.0 | Manter; score comportamental só é liberado com baseline madura. Perfis em aquecimento indicam amostra insuficiente, não falha automática do motor. |
| Correlação | Exploratória e baseada nas evidências disponíveis; não afirma causalidade nem identidade confirmada por igualdade textual. |
| Playbooks | Assistidos/manuais; aprovação registra decisão, não executa comandos externos. |
| Collector | Adaptador/piloto de referência; não apresentar como agente universal instalado, daemon multiplataforma, fila durável, atualização assinada ou anti-tamper. |
| Relatórios | Conclusões limitadas aos registros carregados e às fontes disponíveis no workspace. |
| Security Scanner | Evidência de scanner no commit/execução; não substitui pentest nem garante ausência de vulnerabilidades. |

## 5. Pendências externas remanescentes

Não são módulos ausentes e não devem ser simuladas:
1. Pentest independente e reteste.
2. Teste real de backup e restauração em projeto isolado; medição de RPO/RTO.
3. Revisão de MFA e proteção contra senhas vazadas no projeto Supabase compartilhado, após análise de impacto para todos os aplicativos.
4. Revisão jurídica/operacional de LGPD, retenção, suboperadores, contrato, suporte e SLA.

A verificação anterior registrou alertas do Supabase para opções de MFA insuficientes, proteção contra senhas vazadas desabilitada, alertas de performance/RLS em tabelas de outros produtos e tabelas com RLS sem políticas. Não corrigir globalmente sem análise de impacto: o projeto é compartilhado e mudanças podem afetar Lima Virtual, NAVI e outros sistemas.

## 6. Itens deliberadamente fora do release

- Camada experimental local Intelligence & Quality Layer do PR #5: não integrada, encerrada sem merge.
- Collector universal com instalador, daemon, fila durável, assinatura e anti-tamper: não incluído; manter descrição de piloto.
- Execução automática de playbooks: não incluída; manter aprovação humana e execução manual.
- Classificação UEBA como probabilidade de ameaça: não suportada; score representa desvio de frequência e depende de baseline madura.
- Promessas de cobertura universal, prevenção garantida, disponibilidade/SLA ou certificação: não suportadas sem evidência adicional.

## 7. Conclusão

**Status técnico:** núcleo de software consolidado; serviços centrais ativos.  
**Status operacional informado pelo responsável:** acesso real, inteligência local e testes realizados confirmados como OK.  
**Status de homologação independente:** pentest e restauração ainda não comprovados nesta revisão.  
**Status comercial:** pode ser apresentado dentro do escopo funcional descrito, sem alegações de certificação, cobertura universal ou resposta autônoma.

Esta atualização registra as confirmações do responsável sem confundi-las com evidências independentes que ainda não foram produzidas.
