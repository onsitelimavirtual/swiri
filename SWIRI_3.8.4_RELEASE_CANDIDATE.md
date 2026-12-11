# SWIRI 3.8.4 — Relatório de validação do Release Candidate

**Data da validação:** 10/12/2026  
**Classificação:** Release Candidate para piloto controlado — NÃO aprovado como versão comercial final.  
**Base:** pacote-fonte 3.8.4 consolidado nesta revisão.

**Sincronização pública:** a Edge Function e as políticas RLS foram atualizadas no Supabase. O branch público ainda não recebeu o pacote frontend completo 3.8.4; o `index.html` publicado permanece na base 3.7.0 até a publicação do ZIP completo.

## 1. Escopo da consolidação

- Consolidação da versão visível do console e do Assistente em 3.8.4.
- Atualização do identificador de build do frontend para `2026.12.10.384`.
- Correção da documentação principal, que ainda apresentava 3.7.0 como versão corrente.
- Inclusão dos testes Python de regressão/segurança no workflow de QA 3.8.
- Inclusão da branch `portfoliolimavirtual` no gatilho de push do workflow de contrato.
- Correção de seis políticas RLS em três tabelas SWIRI, substituindo correlações defeituosas por `private.swiri_has_access(workspace_id, ...)`; a correção restringe acesso e não amplia permissões.

## 2. Autorização do Assistente

O `workspace_id` recebido do navegador é tratado como seletor, não como autorização. A Edge Function:

1. exige Bearer JWT;
2. valida a identidade com `auth.getUser()`;
3. valida o formato UUID do workspace;
4. consulta `swiri_workspaces` com o cliente Supabase vinculado ao JWT;
5. autoriza o proprietário por `owner_id` ou membro por vínculo em `swiri_workspace_members`;
6. nega acesso em erro, ausência de registro ou associação inconsistente;
7. mantém as consultas de contexto sob o mesmo JWT e sujeitas a RLS.

A função não usa `service_role`, não escreve no banco e mantém o modo somente leitura. A chave Gemini permanece no backend.

## 3. Testes executados nesta revisão

| Suíte | Resultado | Natureza |
|---|---:|---|
| Node.js `node --test tests/*.test.mjs` | 36/36 aprovados | Contratos e verificações estáticas |
| Python `unittest discover -s tests -p 'test_*.py'` | 50/50 aprovados | Regressão e contratos do Collector/segurança |
| Total | **86/86 aprovados** | Não equivale a teste dinâmico de produção |

## 4. Implantação e validação no Supabase

- Edge Function `swiri-assistant`: implantada e ativa na versão **14**, com `verify_jwt=true`. A leitura posterior da função confirmou validação de proprietário, vínculo explícito em `swiri_workspace_members`, limite de corpo e ausência de `service_role`.
- Migração `swiri_rls_workspace_correlation_fix`: aplicada e registrada no projeto.
- Foram corrigidas seis políticas em três tabelas: `swiri_collector_sync_receipts`, `swiri_correction_proposals` e `swiri_evidence_records`.
- Verificação pós-migração confirmou que todas essas políticas agora chamam `private.swiri_has_access(workspace_id, ...)`, correlacionando a autorização com o workspace da linha.
- Teste transacional com `SET LOCAL ROLE authenticated` e contexto JWT simulado: quatro proprietários conseguiram acesso ao próprio workspace e tiveram acesso negado a workspace alheio.
- Teste transacional com associação temporária `analyst`: acesso permitido ao workspace associado, negado a workspace não associado e leitura do vínculo confirmada.
- Teste de isolamento de leitura com registros sintéticos temporários em evidências, propostas e recibos: usuário autenticado visualizou somente os registros do próprio workspace. A transação foi revertida; nenhum dado de teste permaneceu.

Esses testes exercitam o RLS real no PostgreSQL sob contexto autenticado simulado. Não substituem o teste ponta a ponta via HTTP com duas sessões Supabase reais e tokens independentes.

## 5. Limites da evidência

Os testes executados não comprovam:

- teste HTTP ponta a ponta com dois JWTs de usuários distintos;
- tentativa de adulteração do `workspace_id` pela interface usando duas sessões reais;
- funcionamento ponta a ponta de fontes Windows/Linux reais;
- eficácia de detecção, precisão, recall ou taxa de falsos positivos;
- resistência a pentest, carga ou falhas prolongadas;
- execução de backup e restauração com RTO/RPO medidos.

## 6. Portões comerciais ainda abertos

| Portão | Situação | Evidência necessária |
|---|---|---|
| Isolamento multi-tenant | Pendente | Teste negativo com duas contas e dois workspaces reais, inclusive adulteração de `workspace_id` |
| Pentest | Pendente | Relatório independente, correções e reteste |
| Telemetria real | Pendente | Agentes Windows/Linux homologados e eventos visíveis de ponta a ponta |
| Continuidade | Pendente | Backup protegido, restore em staging e RTO/RPO aprovados |
| Carga e limites | Pendente | Métricas de vazão, latência, 429/5xx e recuperação |
| Privacidade/contratos | Parcial | DPA, retenção/expurgo, suboperadores, transferências, identidade jurídica do fornecedor |
| Comercial/SLA | Pendente | Planos, escopo de suporte, disponibilidade, severidades, RTO/RPO e contrato aprovados |

## 7. Alertas remanescentes do Supabase

A consulta aos Security/Performance Advisors após a migração apontou alertas globais do projeto compartilhado:

- Proteção contra senhas vazadas desabilitada.
- Opções de MFA insuficientes.
- Alertas de initplan RLS e índices ausentes/não utilizados concentrados em outros domínios da mesma instância, não nas tabelas SWIRI identificadas nesta revisão.
- Alertas `RLS enabled no policy` referem-se a `dc5_private.dc5_bootstrap_admin_emails` e `public.divulgacerto_conversion_events`, não ao domínio SWIRI.

Os controles globais de Auth não foram alterados porque podem afetar os demais aplicativos Lima Virtual no mesmo projeto. Exigem decisão administrativa e janela de mudança.

## 8. Decisão

**A versão 3.8.4 está tecnicamente consolidada como Release Candidate para piloto controlado, mas NÃO está aprovada para comercialização como produto final nem para operação crítica.** A aprovação depende do fechamento dos portões acima e da produção das respectivas evidências. Não se declara certificação, conformidade garantida, segurança absoluta ou eficácia de detecção sem validação independente.

## 9. Procedimento de homologação final

1. Criar/confirmar ambiente Supabase de homologação isolado para a bateria completa de aceitação.
2. Validar a versão 14 já implantada no projeto conectado com duas sessões reais e tokens independentes.
3. Confirmar a origem frontend em `SWIRI_ALLOWED_ORIGINS` e a disponibilidade dos segredos do Gemini sem expor seus valores.
4. Executar os cenários positivos e negativos de autorização via HTTP e conferir logs sem expor tokens/dados pessoais.
5. Homologar fontes reais, backup/restauração, carga, contratos e pentest antes de promover a classificação para comercial final.

A migração RLS foi aplicada ao domínio SWIRI no projeto Supabase conectado. As demais alterações globais de Auth não foram realizadas porque o projeto é compartilhado com outros aplicativos.
