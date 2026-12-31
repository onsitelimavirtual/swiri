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

A migração foi aplicada e conferida em produção em 28/12/2026, em 6
partes executáveis separadamente: três funções auxiliares internas
(`swiri_lss_daily`, `swiri_lss_queue`, `swiri_lss_coverage`) sem
permissão de execução para `public`, `anon` ou `authenticated`, e a
função principal como única executável por usuário autenticado —
conferência confirmou principal `true` e auxiliares `false`.

## Também nesta linha de publicação

- Domínio oficial `swiri.limavirtual.com.br`; as 8 Edge Functions aceitam
  o domínio novo e o endereço anterior na transição (padrão no código;
  segredo `SWIRI_ALLOWED_ORIGINS` pode sobrescrever em produção).
- Console de sincronização nomeando cada consulta que falha.
- Página de estado atual: `docs/ESTADO_ATUAL_SWIRI_3.12.md`.

## Limites declarados

Sem score de segurança 0–100, sem confiança não calibrada como probabilidade,
sem média de risk_score como nível de risco e sem verde "seguro" por zero
incidentes. Volume de eventos não é sinônimo de ameaça.

## Alinhamento de superfícies e aprovação (28/12/2026)

- Rótulos que ainda diziam 3.11 (aba Evidence & Resilience, Inteligência
  Integrada, Intelligence Assistant e front de teste) alinhados à 3.12;
  documentos históricos da base 3.11 preservados como histórico.
- Contato de suporte nas superfícies do usuário (rodapé, Termos,
  Privacidade, SECURITY e Trust Center) passou a
  `contato@limavirtual.com.br`.
- Acesso com duas contas diferentes aprovado pelo autor no aparelho:
  cada conta no seu workspace (IDs distintos, mesmo nome padrão) e
  telas carregando.
- Teste negativo A/B de isolamento aprovado pelo autor em 28/12/2026:
  conta A não acessa workspace da conta B, e vice-versa — os seletores
  de cada conta mostram só os próprios workspaces.

- QA local corrigido: o item "Isolamento multi-conta" era um BLOCKED
  fixo no código, que nunca mudava mesmo após a prova com duas contas.
  Agora ele aparece como EXTERNO — não verificável neste navegador,
  com a evidência externa registrada (acesso com 2 contas e teste
  negativo A/B aprovados em 28/12/2026; o QA local em si não verifica
  o isolamento, a evidência é externa). Contadores do
  QA separam aprovados, bloqueados e não verificáveis neste navegador.
- Painel Status da segurança local provado no aparelho do autor
  (risco sem incidente aberto, cobertura em formação).
- Convite de membros por e-mail provado ponta a ponta pelo autor em
  28/12/2026: a Edge Function `swiri-invite` envia o convite via SMTP
  Zoho a partir de `contato@limavirtual.com.br` (mesmo mecanismo do
  Dataservice), com link manual de reserva e aviso honesto se o
  e-mail não sair; o token do convite sobrevive ao login com Google,
  conta diferente não perde o convite e as mensagens de
  Entrar/Criar conta aparecem no topo do modal, em português e com
  orientação. Ao aceitar, o workspace do dono fica compartilhado com
  o convidado no perfil concedido (leitor, admin ou analista) —
  confirmado pelo autor no aparelho. A pendência de validar
  membros/convites ponta a ponta foi retirada.

## Cadastro sem confirmação por e-mail (28/12/2026)

Decisão do autor: cadastro por e-mail/senha cria a conta e entra direto,
sem confirmação por e-mail — comportamento já observado por ele. Textos da
tela alinhados: removidos o botão de reenviar confirmação e as mensagens
que prometiam e-mail de confirmação; pendência correspondente retirada da
documentação. Configuração do Auth global compartilhado não foi alterada.

## Teste real GitHub do portal e regras da fonte (31/12/2026)

Teste marcado a pedido do autor: issue nº 20 criada no repositório do
portal às 00:16 (America/Sao_Paulo); execução nº 4 do workflow
`swiri-github-telemetry` com sucesso — evento
`github.repository.activity` aceito pela ingestão. Como nenhuma regra
ativa cobria esse tipo, a tela Detecções ganhou o botão de instalar,
por workspace, as regras GitHub do portal (push na branch publicada,
média; issue aberta, baixa). Detecção dessa fonte só está provada
após instalar no workspace da integração e gerar novo evento marcado.

## Relatório nomeia cada integração (31/12/2026)

A pedido do autor: o relatório de inteligência operacional não conta
mais as integrações sem nomeá-las. A seção "Integrações e fontes de
telemetria" lista cada fonte do workspace com nome, tipo
(provedor · modo), estado derivado dos dados carregados (recebendo =
evento nas últimas 48 h; ativa sem evento recente; ativa nunca vista;
pendente; degradada/com erro; desabilitada) e última recepção
("nunca" quando nenhum evento foi recebido). Sem fonte cadastrada, o
relatório explica o estado vazio. A recomendação de revisão nomeia as
fontes que não estão recebendo. O JSON ganha `type`, `state`,
`state_label` e último erro por integração; o CSV ganha as colunas
`type_or_provider`, `state`, `state_label` e `last_reception_at`.
