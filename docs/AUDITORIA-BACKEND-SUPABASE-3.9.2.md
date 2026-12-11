# SWIRI 3.9.2 — auditoria complementar do backend Supabase

Data: 11/12/2026  
Escopo: banco Supabase compartilhado Lima Redator, componentes SWIRI  
Método: consultas SQL somente de leitura, Supabase Advisors, inspeção de Edge Functions e comparação com migrations versionadas no repositório.

> Nenhum DDL, grant, dado, usuário, workspace, segredo ou configuração de autenticação foi alterado nesta auditoria.

## Parecer executivo

A arquitetura SWIRI apresenta controles relevantes já implementados: RLS ativo nas 25 tabelas SWIRI examinadas, 54 políticas RLS, credenciais de integração inacessíveis aos papéis cliente e funções principais com validação de JWT ou token próprio. Entretanto, a inspeção encontrou uma falha de privilégio SQL herdada de privilégios padrão do schema `public`, além de lacunas de autorização e governança.

**Classificação atual: bloqueado para homologação comercial até remediação dos privilégios e testes autenticados de isolamento.**

## 1. Achado crítico — privilégios padrão excessivos no schema public

A consulta a `pg_default_acl` mostrou privilégios padrão amplos concedidos a `anon`, `authenticated` e `service_role` para objetos criados por `postgres` e `supabase_admin` no schema `public`.

Para tabelas, os privilégios padrão incluem leitura, escrita, exclusão, TRUNCATE, REFERENCES, TRIGGER e MAINTAIN. Para sequências, incluem leitura/uso/atualização. Para funções, incluem EXECUTE.

Isso é uma configuração de escopo do projeto/schema, não apenas do SWIRI. Novos objetos criados por esses proprietários podem herdar permissões excessivas, salvo revogação explícita.

### Efeito observado nas tabelas SWIRI

- 25 de 25 tabelas SWIRI têm RLS habilitado.
- 54 políticas RLS estão registradas.
- Nenhuma tabela SWIRI examinada está sem política.
- Nenhuma tabela SWIRI examinada usa FORCE ROW LEVEL SECURITY.
- Foram identificadas 40 entradas de ACL para o papel `anon` e 84 para `authenticated` nas tabelas SWIRI.
- `anon` possui privilégios de tabela que incluem TRUNCATE em:
  - `swiri_asset_dependencies`
  - `swiri_behavior_observations`
  - `swiri_behavior_profiles`
  - `swiri_correction_proposals`
  - `swiri_evidence_records`
- `authenticated` também possui TRUNCATE em tabelas SWIRI, incluindo as cinco acima e `swiri_correlation_cases` e `swiri_correlation_evidence`. Há ainda privilégios excedentes como MAINTAIN, REFERENCES e TRIGGER em algumas tabelas.

RLS não substitui privilégios de tabela e não controla TRUNCATE. Embora o Data API/PostgREST não exponha TRUNCATE como operação CRUD comum, manter esse privilégio concedido a papéis cliente viola o princípio do menor privilégio e amplia o impacto de qualquer função ou caminho SQL privilegiado que venha a ser exposto.

### Causa provável identificada nas migrations

As migrations versionadas mostram padrões inconsistentes:
- `202612100001_swiri_3_8_evidence_resilience.sql` cria `swiri_evidence_records` e `swiri_correction_proposals`, mas concede privilégios a authenticated sem primeiro revogar explicitamente todos os privilégios herdados e não revoga anon.
- `202612100001_swiri_behavior_graph_equivalence.sql` cria tabelas comportamentais e de dependência sem remediação explícita de ACL para anon.
- `202612100002_swiri_33_intelligence_security_integrity.sql` revoga DML de authenticated em tabelas comportamentais, mas não corrige todos os privilégios herdados de anon nem todos os privilégios não-DML.
- A migration `20261211030000_swiri_392_correlation_evidence.sql` revoga privilégios de anon/public e concede DML limitado a authenticated, mas não começa com revogação integral de authenticated; por isso privilégios excedentes herdados podem permanecer.

### Remediação recomendada

1. Fazer inventário de dependências dos demais aplicativos que compartilham o mesmo projeto Supabase.
2. Revogar anon integralmente nas tabelas SWIRI.
3. Revogar TRUNCATE, REFERENCES, TRIGGER e MAINTAIN de anon/authenticated em todas as tabelas SWIRI.
4. Revogar de authenticated operações sem política correspondente e conceder somente SELECT/INSERT/UPDATE/DELETE explicitamente necessários por tabela.
5. Corrigir as migrations para que cada tabela nova comece com ACL explícita de menor privilégio.
6. Planejar a correção de privilégios padrão do schema `public` para os proprietários `postgres` e `supabase_admin`. Essa alteração é global e deve ser aplicada somente após análise de impacto em Lima Virtual, Dataservice, Pacific e demais aplicativos que usam o mesmo projeto.

**Não executar uma revogação global sem inventário dos demais aplicativos.**

## 2. P1 — política de atualização permite alteração de owner_id por admin

A política atual `swiri_workspaces_update` permite UPDATE para owner/admin e usa `private.swiri_has_access(id, ['owner','admin'])` tanto em USING quanto em WITH CHECK. A função considera proprietário ou membro com papel permitido. A política não restringe a coluna `owner_id`.

Consequência: um administrador membro pode, em princípio, atualizar `owner_id` para outro usuário existente, mantendo acesso por sua associação de admin. Isso permite transferência de propriedade sem um fluxo dedicado e auditado de transferência.

**Recomendação:** impedir alteração direta de `owner_id` por UPDATE comum. Implementar transferência de propriedade por RPC/Edge Function específica, com confirmação, validação do destinatário, registro de auditoria e política transacional. Testar com duas contas antes de homologar.

## 3. P1/P2 — escopos de integração não aplicados à rota de resultados

A tabela `swiri_integrations` contém a coluna `scopes`. As integrações atuais consultadas têm arrays vazios. A rota `results` de `swiri-ingest` valida o token e limita a consulta ao workspace vinculado, mas não seleciona nem valida `scopes` antes de retornar detecções, observações comportamentais, incidentes e ações.

Se `scopes` representa autorização granular por integração, a rota não a aplica. Se a intenção for acesso amplo de leitura por workspace, documentar essa semântica e evitar expor um campo de escopos sem efeito.

## 4. P2 — hardening de SECURITY DEFINER

As funções privadas `private.swiri_has_access` e `private.swiri_is_workspace_owner` usam `SECURITY DEFINER`, `search_path='' ` e ACL que não concede execução a anon; authenticated possui EXECUTE para uso nas políticas RLS. O corpo valida `auth.uid()` e verifica owner/membership. O padrão observado é adequado para o objetivo, sujeito a testes de autorização.

A função `public.swiri_refresh_behavior_profile` também é SECURITY DEFINER e não tem EXECUTE para anon/authenticated na ACL observada, mas usa `search_path=public, extensions`. Recomenda-se endurecer para `search_path='' ` e manter referências a objetos totalmente qualificadas. Não foi identificada execução direta dessa função pelos papéis cliente.

Os privilégios padrão de EXECUTE para funções novas em `public` tornam obrigatória uma política explícita de REVOKE/GRANT em toda função criada, sobretudo SECURITY DEFINER.

## 5. Controles positivos confirmados

- RLS habilitado nas 25 tabelas SWIRI examinadas; 54 políticas cadastradas.
- Políticas de workspace usam `auth.uid()` e verificação de owner/membership.
- Inclusão/alteração/exclusão de membros é restrita ao proprietário; papéis atribuíveis pela política são admin, analyst e viewer.
- `swiri_integration_credentials`, contador público, visitantes e rate limits têm política de negação para anon/authenticated.
- ACL da tabela de credenciais de integração não concede acesso a anon/authenticated; service_role é o caminho de backend.
- `swiri-api`, `swiri-ops`, `swiri-assistant`, `swiri-intelligence`, `swiri-correlate` e `swiri-analyze` estão ativos com verificação JWT habilitada.
- `swiri-ingest` está sem verificação JWT nativa, mas as rotas de evento/resultados validam token próprio aleatório por hash, vínculo de integração e estado de revogação. Rotas de provisionamento/revogação validam sessão de usuário e papel owner/admin.
- `swiri-public` é endpoint público do contador, com validação do UUID, limite de corpo e rate limit por IP hash. A origem do IP via cabeçalhos de proxy merece teste específico contra spoofing.
- A trilha de auditoria usa hash encadeado por workspace e triggers que impedem UPDATE/DELETE por caminhos normais.

## 6. Alertas atuais do Supabase

### Segurança/Auth — warnings globais do projeto
- Leaked Password Protection desabilitada.
- Opções de MFA insuficientes.

São alertas de autenticação do projeto compartilhado, não exclusivos do SWIRI. Ativar MFA pode alterar o fluxo de login; validar compatibilidade e plano de adoção antes de exigir MFA de todos os usuários.

### Performance
O Advisor identificou 15 foreign keys sem índice no projeto; 3 pertencem ao SWIRI:
- `swiri_correlation_cases.created_by`
- `swiri_correlation_evidence.captured_by`
- FK composta `swiri_correlation_evidence(workspace_id, telemetry_event_id)`

Os alertas de RLS initplan observados nesta consulta afetam outras tabelas de aplicativos e não foram atribuídos às tabelas SWIRI.

### Alertas não pertencentes ao SWIRI
O Advisor reporta RLS sem política em `public.divulgacerto_conversion_events` e `dc5_private.dc5_bootstrap_admin_emails`. Não alterar durante a remediação SWIRI sem auditoria específica desses produtos.

## 7. Governança das migrations

O histórico do banco contém migrações SWIRI desde `20261209134904_swiri_production_backend_v1`, além de migrações posteriores de RLS, inteligência, UEBA, ingestão e correlação. O diretório `supabase/migrations` do repositório contém apenas um subconjunto de migrations SWIRI posteriores; não contém a baseline inicial que criou o backend de produção e várias migrations registradas no banco.

**Impacto:** o repositório, isoladamente, não é uma fonte completa e comprovada para reconstruir o schema de produção do zero. É necessário reconciliar histórico Supabase e migrations versionadas, sem reaplicar migrations existentes nem criar versões duplicadas.

## 8. Situação de homologação

| Controle | Resultado |
|---|---|
| RLS habilitado nas tabelas SWIRI | Confirmado |
| Políticas RLS presentes | Confirmado |
| ACL de menor privilégio | **Falhou — revogações pendentes** |
| Isolamento real entre três contas | Pendente |
| Escrita/alteração/exclusão cruzada | Pendente |
| Transferência de owner | **Precisa de correção e teste** |
| Testes de Edge Functions com sessões reais | Pendente |
| Pentest independente | Pendente |
| MFA e proteção contra senha vazada | Pendente |
| Reconciliação integral de migrations | Pendente |

**Conclusão:** não homologar para comercialização até tratar o achado de ACL, revisar transferência de proprietário e executar testes autenticados com três contas. As consultas realizadas nesta etapa foram somente de leitura.
