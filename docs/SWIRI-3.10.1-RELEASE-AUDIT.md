# SWIRI 3.10.1 — Auditoria de release

Data da auditoria: 11/12/2026

## Resultado de engenharia

- Frontend versionado como 3.10.1: cabeçalho, QA, Evidence & Resilience, Assistente, engines, cache-busting e relatório operacional alinhados.
- Cliente Supabase único preserva `swiri-auth-v1`, persistência, renovação automática, detecção do retorno OAuth e PKCE.
- Criação de workspace autenticada pelo endpoint implantado `swiri-api/workspace`; frontend só seleciona o novo registro após leitura autorizada com o JWT.
- QA aprimorado: inventário vazio de integrações não é aprovado; grafo exige relações com evidência forte; histórico identifica cada execução sem remover registros históricos.
- Workflows executados no commit `e1f2c33026b7217fada3d74bb5b2b8919076673e`: Contract QA, Frontend QA, Collector static QA, GitHub Telemetry e Security Scanner concluídos com sucesso.

## Backend e controles de acesso

Projeto Supabase conectado: `xacuawtdrdqjoyxmkykg`.

- Edge Function `swiri-api`: versão 9, ativa, JWT obrigatório.
- Rota `POST workspace`: autentica a sessão, cria o workspace com `owner_id` igual ao usuário autenticado, cria associação inicial `owner` e registra evento `workspace.created`.
- RLS: leitura de workspaces via `private.swiri_has_access`; gestão de membros limitada ao owner; papéis de membros restritos a admin, analyst e viewer.
- Nenhuma migration ou deploy de Edge Function foi realizado nesta release.

## Evidência operacional do Supabase

A captura do usuário corresponde à execução mais recente do workspace selecionado: **18/28 aprovados, 0 falhas, 10 bloqueados**. A consulta administrativa de contagens confirma que esse workspace tinha:
- 1 integração, nenhuma ativa;
- 0 regras habilitadas;
- 0 detecções persistidas;
- 0 eventos de telemetria;
- 0 baselines ativos;
- 0 relações de dependência;
- 10 execuções de QA, nenhuma aprovada.

Há outros workspaces com dados operacionais, mas nenhum conjunto consultado comprova sozinho todos os critérios de homologação. Em um workspace havia 231 eventos, 11 regras habilitadas e 1 baseline ativa, mas nenhuma detecção nem dependência; as execuções recentes permaneciam bloqueadas por falta de amostras para regras específicas, sinais positivos e grafo.

## Segurança da conta/projeto

Os Security Advisors do Supabase registraram dois avisos de configuração:
1. opções de MFA insuficientes;
2. proteção contra senhas vazadas desativada.

Esses avisos não invalidam os testes estáticos da release, mas precisam ser tratados antes de uma aprovação de segurança operacional/comercial.

## Critérios que continuam pendentes para homologação operacional

- configurar ao menos uma integração válida no workspace de operação e confirmar recebimento de eventos reais;
- amostras reais para regras de segurança relevantes e sinais positivos/benignos revisados por analista;
- baseline UEBA madura por ator/origem/tipo;
- relações de dependência documentadas com fonte e confiança adequadas;
- teste de isolamento entre três contas e três workspaces com JWTs reais (o teste contratual no GitHub não substitui essa execução);
- pentest independente, MFA e proteção contra senhas vazadas;
- teste de backup/restauração com RPO/RTO.

## Classificação

**Release de software 3.10.1:** validada pelos workflows automatizados listados acima.

**Homologação operacional e prontidão comercial:** não aprovada ainda. O QA permanece bloqueado por ausência de evidências reais; não converter bloqueios em aprovações artificiais.
