# SWIRI 3.11 — adendo documental de entrega e aceite

**Data:** 20/12/2026  
**Release:** SWIRI 3.11  
**Branch de referência:** `portfoliolimavirtual`  
**Documento de aceite:** [ENTREGA_SWIRI_3.11_CONSOLIDACAO.md](ENTREGA_SWIRI_3.11_CONSOLIDACAO.md)

## 1. Finalidade e precedência

Este adendo atualiza a documentação técnica, arquitetural, de casos de uso, Trust Center e prontidão comercial para refletir a formalização da entrega funcional do SWIRI 3.11. Onde documentos anteriores ainda usam expressões como “candidate”, “em revisão” ou “produção de referência 3.10.1”, essas expressões devem ser interpretadas como histórico da revisão de 12/12/2026, e não como o status final do aceite registrado em 20/12/2026.

Este adendo não apaga o histórico técnico nem transforma verificações não executadas em evidência. O termo de entrega e aceite é a referência principal para o estado final do release.

## 2. Decisão de entrega

**ENTREGA FUNCIONAL SWIRI 3.11 — APROVADA.**

O aceite considera:
- consolidação documental e de escopo no repositório;
- serviços centrais SWIRI observados ativos na revisão;
- confirmação do responsável de que o acesso ao ambiente real está OK;
- confirmação do responsável de que a inteligência local está funcionando;
- confirmação do responsável de que os testes realizados foram OK.

As três confirmações operacionais são declarações do responsável pelo projeto, registradas como tais. Não devem ser apresentadas como execução independente de testes por auditor externo.

## 3. Arquitetura e componentes entregues

O escopo funcional inclui console web, autenticação e autorização por workspace, ativos, integrações, ingestão autenticada, regras e análise determinística, detecções, evidências, correlação exploratória, inteligência local/UEBA 2.0 com critérios de maturidade, assistente somente leitura, playbooks assistidos com aprovação humana, QA, auditoria e relatórios.

Os serviços observados ativos na revisão foram: `swiri-api`, `swiri-ingest`, `swiri-analyze`, `swiri-intelligence`, `swiri-correlate`, `swiri-ops`, `swiri-assistant` e `swiri-public`. A presença e o estado observado não equivalem a teste de carga, disponibilidade garantida ou homologação independente de cada integração.

## 4. Limites de produto que permanecem

- O SWIRI é uma plataforma de gestão, triagem e inteligência operacional assistida.
- Não deve ser anunciado como EDR, SIEM universal, SOAR autônomo, MDR, SOC gerenciado, prevenção garantida ou resposta automática.
- O Collector permanece adaptador/piloto de referência, não agente universal.
- Playbooks permanecem assistidos/manuais; aprovação registra decisão, não executa comandos externos.
- Correlação é exploratória e não prova causalidade ou identidade.
- UEBA libera score comportamental somente quando a baseline atende aos critérios de maturidade; score representa desvio de frequência, não probabilidade calibrada de ameaça.
- Relatórios refletem os dados carregados e disponíveis no workspace, não uma extração integral presumida do banco.

## 5. Controles externos que não integram o aceite funcional

Permanecem sem evidência de conclusão independente:
1. Pentest independente e reteste.
2. Teste real de backup e restauração em ambiente isolado, com RPO/RTO medidos.
3. Revisão de MFA e proteção contra senhas vazadas no projeto Supabase compartilhado, com análise de impacto para os demais aplicativos.
4. Revisão jurídica/operacional de LGPD, retenção, suboperadores, contrato, suporte e SLA.

Esses itens são controles externos de segurança, continuidade e governança. Não são módulos funcionais retirados do SWIRI e não invalidam o aceite funcional delimitado, mas impedem alegações de certificação independente, ausência absoluta de vulnerabilidades ou prontidão irrestrita.

## 6. Orientação para atualização dos documentos

- **Relatório técnico:** considerar o release funcional 3.11 aprovado; distinguir evidência observada de confirmação declarada pelo responsável.
- **Arquitetura:** descrever os serviços e os fluxos atuais sem afirmar redundância, HA, SLA ou cobertura universal.
- **Casos de uso:** manter os casos e limites; não converter critérios de aceite descritos em prova de execução integral.
- **Trust Center:** atualizar o status de transparência e manter as validações independentes pendentes explícitas.
- **Prontidão comercial:** permitir apresentação e oferta somente dentro do escopo funcional descrito, com limites, responsabilidades e condições contratuais claras; não declarar certificação ou homologação irrestrita.

## 7. Controle de versão

Este adendo acompanha o termo de entrega e aceite final. A atualização de PDFs reproduz o conteúdo documental vigente e não cria evidência técnica adicional. Qualquer novo resultado de pentest, restore, MFA, LGPD ou teste independente deverá ser registrado com data, escopo, responsável e evidência específica.

**Referência principal:** [Termo de Entrega SWIRI 3.11](ENTREGA_SWIRI_3.11_CONSOLIDACAO.md).

Copyright © 2026 Lima Virtual.