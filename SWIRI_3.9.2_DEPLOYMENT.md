# SWIRI 3.9.2 — Implantação e homologação

## Produção
- Supabase: Lima Redator (`xacuawtdrdqjoyxmkykg`).
- Migration: `swiri_392_correlation_evidence` aplicada.
- Edge Function: `swiri-correlate`, ativa, JWT obrigatório.
- Frontend: `onsitelimavirtual/swiri`, branch `portfoliolimavirtual`.

## Teste funcional
1. Entre com uma conta autorizada e selecione um workspace com telemetria.
2. Abra Adaptive Intelligence Correlation e execute 24 horas.
3. Confira eventos consultados, candidatos, casos persistidos e hashes de evidência.
4. Repita com janelas de 1h e 168h.
5. Confirme que eventos sem diversidade de fonte/tipo não geram casos.

## Teste negativo
Use outra conta sem acesso ao workspace e confirme que o acesso é negado por RLS.

## Aceite
Migration aplicada, função autenticada, casos idempotentes, evidências verificáveis e isolamento entre workspaces. Carga, pentest e recuperação continuam pendentes.
