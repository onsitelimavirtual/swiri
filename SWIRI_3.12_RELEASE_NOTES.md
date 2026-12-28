# SWIRI 3.12 — Status da segurança local

Painel novo no Dashboard Operacional, abaixo dos quatro cartões atuais:

- **Risco operacional** (sem incidente aberto / atenção / crítico) e
  **cobertura de evidência** (observada / em formação / sem evidência),
  separados e sem nota inventada.
- Gráfico de colunas empilhadas por dia (eventos por severidade declarada
  pela fonte), marcadores de novas detecções e de incidentes detectados,
  seletor de 7/14/30 dias (14 padrão) e filtro por fonte.
- Painéis de fila atual, fontes (recebendo / sem evento recente / com erro /
  nunca vistas, com idade do último evento) e cobertura (UEBA maduro × em
  aquecimento e último QA).
- Tabela acessível com os mesmos números; SVG/CSS próprio, sem biblioteca
  externa, compatível com a CSP atual.
- Estado vazio honesto e falha de consulta como "Status indisponível",
  nunca zeros disfarçados de resultado.

## Backend

Migração `supabase/migrations/20261228170000_swiri_local_security_status.sql`:
RPC somente leitura `swiri_local_security_status`, com validação de acesso
(owner ou membro, fail closed), agregação diária no fuso America/Sao_Paulo e
índices de apoio. Sem a migração aplicada, o painel mostra "Status
indisponível" e o restante do dashboard funciona normalmente.

## Limites declarados

Sem score de segurança 0–100, sem confiança não calibrada como probabilidade,
sem média de risk_score como nível de risco e sem verde "seguro" por zero
incidentes. Volume de eventos não é sinônimo de ameaça.
