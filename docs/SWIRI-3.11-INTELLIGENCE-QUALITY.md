# SWIRI 3.11.0 — Intelligence & Quality Layer

## Objetivo
Camada aditiva de qualidade de dados, priorização explicável, análise contextual e governança de rascunhos. Não substitui nem altera ingestão, regras, detecções, incidentes, correlação, playbooks, autenticação, Supabase, esquema ou RLS.

## Componentes
- Quality Gate: valida event_type, observed_at, source, data, tamanho, payload e campos potencialmente sensíveis. Ausência de workspace_id gera WARNING, nunca PASS.
- Rule Coverage: compara regras explicitamente habilitadas com tipos de evento informados; aponta tipos sem regra e regras sem amostra. Não mede eficácia.
- Decision Engine: índice heurístico com pesos explícitos: severidade 30%, qualidade da fonte 20%, criticidade do ativo 20%, força da evidência 20%, exposição 10%. Fatores são informados em escala 0–5; ausência reduz confiança.
- Pareto: identifica alternativas não dominadas para critérios em que valores menores são preferíveis.
- Context Engine: identifica conflitos textuais e perguntas de investigação.
- Governance Draft: rascunho local pendente de revisão humana; sem persistência backend, integração ou execução.

## Segurança
- Sem rede, dependências externas ou operações Supabase.
- Sem alterações de schema, RLS, buckets, secrets ou configurações globais.
- Não altera motores existentes, severidade, score oficial, incidentes ou playbooks.
- Rascunhos vivem apenas na página e não são registros formais de auditoria.
- Não inserir dados pessoais, segredos ou payloads confidenciais em exemplos.

## Limitações
Quality Gate é validação local, não substitui backend. Rule Coverage é estrutural, não prova eficácia. Decision Engine não é probabilidade calibrada nem severidade oficial. Pareto assume minimização de todos os critérios. Context Engine usa padrões textuais. Governance Draft não equivale a aprovação formal nem execução segura. Testes unitários não comprovam isolamento multiusuário; isso requer E2E autenticado em workspaces distintos.

## QA
\`node --check swiri-intelligence-kernel.js\`
\`node --check swiri-intelligence-ui.js\`
\`node --test tests/swiri-intelligence-layer.test.mjs\`
