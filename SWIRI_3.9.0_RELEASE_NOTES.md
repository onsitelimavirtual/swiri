# SWIRI 3.9.0 — Intelligent Security Operations & Extended Detection

## Objetivo da versão
Aumentar a confiabilidade da telemetria, a qualidade da classificação, a rastreabilidade das evidências e a capacidade de expansão sem enfraquecer o isolamento multi-workspace.

## Melhorias implementadas nesta entrega
1. Normalização explícita das severidades GitHub para o enum SWIRI: `low`, `medium`, `high`, `critical`.
2. Code Scanning: `error` → `high`, `warning` → `medium`, `note` → `low`.
3. Dependabot: `critical` e `high` preservados, `moderate` → `medium`, `low` preservado.
4. Secret Scanning classificado como prioridade operacional `high`; o relatório deixa claro que isso não é severidade nativa fornecida pela API.
5. Payload de alerta inclui `alert_class` e `alert_state`, além do número e da classificação, para facilitar auditoria e diagnóstico.
6. Identificação 3.9.0 sincronizada no console, Assistente, QA e cache-buster do módulo.
7. Documentação e testes de contrato ampliados.

## Expansão quantitativa planejada
- Catálogo de fontes: GitHub, identidade, endpoint, cloud e cadeia de suprimentos, com status por integração e evidência.
- Catálogo de regras: manter as 11 regras existentes como baseline; adicionar novas regras somente após definição de fonte, payload, teste positivo e negativo e responsável.
- Evidência: registrar origem, identificador externo, horário, severidade original do provedor, severidade normalizada e versão da regra.
- QA: cada regra deve ter teste positivo, negativo, tipo incorreto, fonte incorreta e campos ausentes.
- Correlação: evoluir para agrupamento por ativo, ator, janela temporal e cadeia de eventos, sem elevar score por mera coincidência.
- Digital Twin: cadastrar apenas relações confirmadas, com fonte, data e responsável.
- Observabilidade: métricas de latência, duplicidade, rejeição, eventos por fonte, regras avaliadas, correspondências e detecções persistidas.

## Metas de evolução — não são resultados já alcançados
- 100% das regras habilitadas com fixtures positivas e negativas.
- 100% das integrações ativas com teste de credencial e evento de ponta a ponta.
- 0 divergências de enum de severidade conhecidas nas fontes homologadas.
- 100% das detecções com vínculo a evento, regra/versionamento e workspace.
- Redução mensurável de eventos não classificados e duplicados.
- Nenhuma meta de cobertura será considerada atingida sem evidência real de fonte.

## Critérios de aceitação da 3.9.0
- Testes automatizados locais aprovados.
- Workflow YAML e blocos Bash sintaticamente válidos.
- Revisão de payload sem conteúdo sensível.
- Deploy de homologação e execução real do GitHub Actions.
- QA Evidence-Driven executado no workspace com evidências observadas.

## Limites e status
Esta entrega é um Release Candidate de código. Não foi implantada no GitHub Pages, GitHub Actions ou Supabase por esta geração do pacote. A normalização de severidade foi validada estaticamente; execução real, teste com duas contas, pentest, carga e restauração permanecem pendentes. Não declarar prontidão comercial plena.
