# SWIRI 3.12 — Estado atual

**Autor:** Nailson Rodrigues de Lima
**Atualizado em:** 28/12/2026
**Endereço oficial:** https://swiri.limavirtual.com.br/
**Endereço anterior (transição):** https://onsitelimavirtual.github.io/swiri

O SWIRI é uma plataforma web de governança de evidência e triagem de
segurança, pensada para piloto assistido em MSP pequena. Não substitui
SIEM, XDR ou SOAR, não executa comandos em endpoints, firewalls,
identidades ou serviços externos, e não declara ambiente seguro a partir
de ausência de detecções.

## O que está publicado e provado

- **Versão 3.12** no domínio próprio, com login, workspace e dashboard
  operacionais.
- **Cadastro por e-mail/senha sem confirmação por e-mail:** comportamento
  aceito pelo autor em 28/12/2026 — a conta é criada e entra direto,
  sem e-mail de confirmação. A tela não oferece reenvio de confirmação.
- **Origens das Edge Functions:** as 8 funções (`swiri-api`, `swiri-ops`,
  `swiri-analyze`, `swiri-assistant`, `swiri-correlate`, `swiri-ingest`,
  `swiri-intelligence`, `swiri-public`) aceitam o domínio oficial e o
  endereço anterior, mantido na transição. O padrão está no código
  versionado; em produção, o segredo `SWIRI_ALLOWED_ORIGINS` do Supabase
  pode sobrescrever a lista (valor cadastrado só no painel, nunca no
  repositório). Origem nova fora da lista faz o navegador bloquear a
  resposta da função (CORS) — foi a causa do aviso "Sincronização
  parcial" no domínio novo, corrigida e provada no aparelho do autor
  (Backend conectado, falhas de consulta: 0, telemetria exibida).
- **Console de sincronização:** quando uma das consultas falha, o console
  interno nomeia a consulta (Dashboard, Ativos, Integrações etc.) e o
  erro, em vez de só contar falhas.
- **Telemetria real** de fontes GitHub, regras, playbooks, QA, perfis
  comportamentais em aquecimento e trilha de auditoria carregando no
  workspace principal.
- **Schema versionado** (27 tabelas `swiri_*` com RLS) e rebuild
  comprovado em projeto descartável, com as 8 Edge Functions publicadas
  nesse ambiente e front de teste separado. Ambiente de pentest/demo
  permanente e resetável, com QA sem erros no cenário demo.
- **Acesso com duas contas aprovado pelo autor em 28/12/2026:** login e
  telas (dashboard, QA, inteligência) carregando com duas contas
  diferentes, cada uma no seu workspace — mesmo nome padrão
  "SWIRI — Workspace principal", IDs distintos (sufixo do seletor) e
  contadores diferentes. Isso prova acesso multi-conta com workspaces
  separados em uso real.
- **Teste negativo A/B de isolamento aprovado pelo autor em
  28/12/2026:** conta A não acessa workspace da conta B, e vice-versa —
  os seletores de cada conta mostram só os próprios workspaces, sem os
  da outra conta.
- **Painel Status da segurança local provado no aparelho do autor em
  28/12/2026:** leitura "risco sem incidente aberto, cobertura em
  formação", com gráfico de 14 dias e motivos escritos.
- **QA local honesto sobre isolamento:** o item "Isolamento multi-conta"
  do QA no navegador não é um teste que roda ali — ele aparece como
  EXTERNO ("não verificável neste navegador"), registrando a evidência
  externa acima — acesso com duas contas e teste negativo A/B aprovados
  em 28/12/2026 — em vez de um BLOCKED fixo que nunca mudava. O QA
  local em si não verifica o isolamento; a evidência é externa.
- **Membros e convites provados ponta a ponta pelo autor em
  28/12/2026:** convite por e-mail (Edge Function `swiri-invite`, envio
  via SMTP Zoho a partir de `contato@limavirtual.com.br`, com link
  manual de reserva e aviso honesto se o e-mail não sair) e papel
  (admin/analyst/viewer — admin, analista ou leitor), link de 7 dias
  de uso único, token gravado só como hash SHA-256 e preservado
  durante o login com Google, aceite logado com o e-mail convidado.
  Ao aceitar, o workspace do dono fica compartilhado com o convidado
  no perfil concedido — confirmado pelo autor no aparelho.
- **SMTP próprio** para e-mails de autenticação, com redefinição de senha
  provada.

## Painel Status da segurança local (3.12)

Painel no Dashboard Operacional, abaixo dos quatro cartões atuais:

- **Risco operacional** (sem incidente aberto / atenção / crítico) e
  **cobertura de evidência** (observada / em formação / sem evidência),
  separados e sem nota inventada. Zero incidentes não vira verde
  "seguro": sem evidência suficiente, a cobertura diz isso.
- **Gráfico de colunas empilhadas por dia** — eventos por severidade
  declarada pela fonte, marcadores de novas detecções e de incidentes
  detectados, seletor de 7/14/30 dias (14 padrão) e filtro por fonte,
  com detalhe por toque/foco e tabela acessível com os mesmos números.
- **Painéis de fila atual, fontes** (recebendo / sem evento recente /
  com erro / nunca vistas, com idade do último evento) **e cobertura**
  (UEBA maduro × em aquecimento e último QA).
- **Estados honestos:** período sem eventos mostra "Nenhum evento
  recebido neste período. Isso indica ausência de evidência, não
  ausência de ameaça."; falha de consulta mostra "Status indisponível",
  nunca zeros disfarçados de resultado.

### Backend do painel

Migração `supabase/migrations/20261228170000_swiri_local_security_status.sql`,
aplicada e conferida em produção em 28/12/2026:

- RPC somente leitura `swiri_local_security_status`, com validação de
  acesso ao workspace (owner ou membro, fail closed), agregação diária
  no fuso America/Sao_Paulo e índices de apoio. É a única função do
  conjunto executável por usuário autenticado.
- Três funções auxiliares internas (`swiri_lss_daily`,
  `swiri_lss_queue`, `swiri_lss_coverage`) sem permissão de execução
  para `public`, `anon` ou `authenticated` — ninguém as chama direto;
  só a função principal as executa. Conferência executada pelo autor
  confirmou: principal `true`, auxiliares `false`.
- A agregação é feita no servidor; o painel não monta o período só com
  os eventos mais recentes carregados no navegador.

### O que o painel nunca mostra

- Score de segurança de 0 a 100.
- Confiança técnica não calibrada como probabilidade.
- Média de `risk_score` como nível de risco do ambiente.
- Score comportamental enquanto o perfil estiver em aquecimento.
- Percentual de QA como percentual de segurança.
- Volume de eventos como sinônimo de ameaça.

## Teste real da integração GitHub do portal (31/12/2026)

- A integração do portal é o workflow `swiri-github-telemetry.yml` no
  repositório `onsitelimavirtual/Lima-virtual-tecnologia` (o código do
  site tecnologia.limavirtual.com.br), não visitas ao site. Ele envia
  atividade do repositório (push na branch publicada, issues e pull
  requests) como evento `github.repository.activity`, severidade baixa,
  para a função `swiri-ingest`, que só aceita com credencial válida e
  responde `ok`/`accepted` — o workflow falha se a ingestão recusar.
- Evidência: as 3 execuções até 23/12/2026 correspondem aos 3 eventos
  do relatório operacional de 31/12/2026. Em 31/12/2026 às 00:16
  (America/Sao_Paulo), a pedido do autor, foi criada a issue marcada
  nº 20 no repositório do portal; a execução nº 4 do workflow terminou
  com sucesso em 15 s, provando fonte → ingestão aceita no workspace
  da credencial cadastrada.
- Limite provado no mesmo teste: nenhuma das 6 regras ativas cobria
  `github.repository.activity` (todas exigem
  `risk_indicator: suspicious`, ausente nesse payload), então evento
  chegando não virava detecção. Correção publicada na tela
  Detecções: botão "Instalar regras GitHub do portal neste workspace"
  (dono/admin) cria e ativa duas regras de triagem —
  publicação na branch publicada (média) e issue aberta (baixa).
  O autor instalou as regras no workspace da integração, novo evento
  marcado foi gerado (issue nº 21, 00:22) e as fotos dele provaram a
  cadeia completa fonte → evento → regra → detecção: 7 eventos,
  1 detecção nova, 0 incidentes, 1 fonte recebendo. Ele cadastrou
  outra fonte em seguida e ela apareceu corretamente.
- Relatório operacional (31/12/2026, a pedido do autor): a seção
  "Integrações e fontes de telemetria" nomeia cada fonte com tipo,
  estado derivado dos dados carregados (recebendo = evento nas
  últimas 48 h; sem evento recente; nunca vista; pendente;
  degradada/com erro; desabilitada) e última recepção. JSON e CSV
  carregam os mesmos campos; estado vazio é explicado, sem inventar.

## Pendências honestas

- URL Configuration do Auth no projeto de teste.
- Matriz de 42 testes do plano de pentest seguro ainda não executada.
- Revogar o token que apareceu em foto em 21/12/2026 (não reutilizar;
  revogação não confirmada).
- Publicar em produção a `swiri-assistant` com quota (código versionado;
  deploy não confirmado).
- Projeto Supabase dedicado para o SWIRI (hoje compartilhado), antes de
  vender para cliente com dados reais.
- Pilotos pagos com MSPs: hipótese de preço a validar, sem cliente
  pagante comprovado até aqui.
- Pentest independente, backup/restauração ensaiados e calibração de
  detecções com conjunto rotulado seguem como trabalho futuro.

## Documentos relacionados

- [Notas da versão 3.12](../SWIRI_3.12_RELEASE_NOTES.md)
- [Relatório técnico 3.11](RELATORIO_TECNICO_SWIRI_3.11.md)
- [Arquitetura e infraestrutura 3.11](ARQUITETURA_SWIRI_3.11.md)
- [Catálogo de casos de uso 3.11](CASOS_DE_USO_SWIRI_3.11.md)
- [Política de Segurança](../SECURITY.md)

Os documentos 3.11 descrevem a base anterior e continuam válidos onde
não foram substituídos por esta página; em divergência, vale o estado
3.12 acima.
