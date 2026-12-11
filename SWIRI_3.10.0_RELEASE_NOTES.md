# SWIRI 3.10.0 — Integrated Operational Intelligence

Data: 11/12/2026

## Entregue
- Knowledge Retrieval: recuperação lexical ponderada em coleção local curada.
- Investigation Desk: triagem de detecções, perguntas de validação, nota de investigação no Evidence Vault e proposta de revisão humana.
- Asset Context: enriquecimento usando ativos do workspace ativo.
- Code & Configuration Review: scanner heurístico executado localmente no navegador.
- Evidence Vault: reutilização de `swiri_evidence_records` com SHA-256 para snapshots investigativos.

## Controles preservados
- Isolamento por workspace e RLS existentes.
- Nenhuma migração de banco ou mudança global no Supabase.
- Nenhuma alteração automática em severidade, detecções, incidentes ou regras.
- Propostas permanecem pendentes de revisão humana; nenhuma execução externa.
- Código analisado não é enviado ao backend.

## Validação
- Testes do kernel de recuperação e revisão heurística adicionados ao workflow de QA.
- Contrato QA e frontend QA executados no GitHub Actions.
- Homologação autenticada de ponta a ponta, perfis reais e teste de isolamento multi-workspace continuam necessários.

## Limitações
Busca lexical não é LLM ou busca semântica. Scanner por padrões não é SAST completo, pentest nem garantia de segurança. O Evidence Vault nesta versão armazena snapshots JSON; não inclui upload binário, OCR, antivírus ou retenção documental forense.
