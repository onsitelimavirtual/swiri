# SWIRI 3.9.2 — Adaptive Security Intelligence & Evidence Correlation

## Entrega
Correlação multissinal persistida e cadeia de evidências própria, sem substituir a telemetria original nem promover correlação exploratória a incidente confirmado.

## Implementado
- Edge Function `swiri-correlate`, JWT obrigatório e cliente Supabase vinculado ao JWT do usuário.
- Leituras e gravações protegidas por RLS; sem chave service-role.
- Janela configurável de 1 a 168 horas; até 500 eventos por execução.
- Correlação por referência pseudonimizada de repositório, ativo ou ator.
- Exigência de pelo menos dois eventos e diversidade de fontes ou tipos.
- Persistência idempotente em `swiri_correlation_cases` e `swiri_correlation_evidence`.
- Hash SHA-256 por snapshot e releitura de evidências persistidas.
- Interface conectada e Assistente autorizado a consultar os novos registros.
- Sem criação automática de detecções/incidentes ou execução de playbooks.

## Implantação
- Migration aplicada ao projeto Lima Redator (`xacuawtdrdqjoyxmkykg`).
- Edge Function `swiri-correlate` ativa, versão 1, JWT obrigatório.
- Frontend publicado no GitHub Pages pela branch `portfoliolimavirtual`.

## Limitações
A força de correlação é heurística, não probabilidade calibrada. A homologação ainda exige teste com eventos reais, duas organizações, carga, pentest e restauração. Status: Release Candidate para homologação, não aprovação comercial plena.
