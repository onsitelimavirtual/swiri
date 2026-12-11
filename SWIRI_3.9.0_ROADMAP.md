# SWIRI 3.9.0 — Plano de crescimento qualitativo e quantitativo

## Eixos qualitativos

### Precisão de detecção
- Normalização por fonte e versão de esquema.
- Separação entre severidade nativa, prioridade operacional e score de risco.
- Testes positivos/negativos e regressão por regra.
- Evidência imutável e explicação de correspondência.

### Segurança e governança
- JWT validado no backend e autorização explícita por workspace.
- RLS testado com usuários de organizações distintas.
- Segredos armazenados somente em Secrets/credenciais hash; nunca em telemetria.
- Ações recomendadas permanecem sujeitas a aprovação humana.
- Auditoria de emissão/revogação de credenciais e leitura de resultados.

### Inteligência operacional
- Correlação temporal por ator, ativo e repositório.
- Baseline UEBA com janela e maturidade explícitas.
- Digital Twin com proveniência de cada relação.
- Assistente deve citar fontes consultadas, contagens e limitações; não inferir que zero registros significa ausência de ameaça.

## Eixos quantitativos

| Indicador | Baseline observada | Critério de evolução |
|---|---:|---|
| Regras ativas | 11 | ampliar somente com evidência e testes |
| Integrações cadastradas | 4 | medir ativas e testadas ponta a ponta |
| Playbooks | 4 | medir execuções, aprovações e reversibilidade |
| Eventos GitHub atribuídos | 159 | medir eventos aceitos, deduplicados e úteis |
| Cobertura de regras | 0% no relatório | medir por regra com eventos reais compatíveis |
| QA | 22/32 aprovados | reduzir bloqueios com evidência, não com relaxamento |
| Digital Twin | 0 dependências | cadastrar relações confirmadas e rastreáveis |

## Novos indicadores operacionais
- ingest_success_rate;
- ingest_rejection_rate;
- duplicate_event_rate;
- p50/p95_ingest_latency;
- rules_evaluated_count;
- rules_matched_count;
- detections_created_count;
- evidence_completeness_rate;
- integrations_active_and_verified;
- workspace_isolation_test_status;
- backup_restore_last_verified_at.

## Política de crescimento
Não aumentar a contagem de regras, fontes ou integrações apenas para melhorar indicadores. Cada acréscimo precisa de documentação, origem, schema, teste positivo, teste negativo, controle de acesso e evidência de homologação.
