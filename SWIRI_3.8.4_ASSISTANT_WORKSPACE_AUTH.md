# SWIRI — Correção pontual de autorização do Assistente

## Escopo
Correção da validação do workspace na Edge Function `swiri-assistant`. O valor `workspace_id` recebido do navegador é tratado somente como seletor e não como evidência de autorização.

## Regra de autorização
1. A função exige Bearer JWT e valida a sessão com `auth.getUser()`.
2. O ID do workspace deve ter formato UUID válido.
3. O registro do workspace é consultado usando o cliente Supabase vinculado ao JWT do usuário, mantendo RLS.
4. O proprietário é autorizado somente quando `swiri_workspaces.owner_id` corresponde ao `auth.uid()` retornado pelo Supabase Auth.
5. Para os demais usuários, exige-se vínculo explícito em `swiri_workspace_members`, com correspondência simultânea de `workspace_id` e `user_id`.
6. Erro, ausência de registro ou inconsistência na consulta de associação resulta em HTTP 403 (fail closed).
7. As consultas de contexto continuam usando o mesmo cliente com JWT e filtros `workspace_id`; nenhuma chave `service_role` é usada.

## Não alterado
- Nenhuma política RLS foi removida ou relaxada.
- Nenhuma permissão foi ampliada.
- Nenhuma escrita ou ação operacional foi adicionada ao Assistente.
- A chave Gemini permanece exclusivamente no backend.
- Limites de entrada, CORS, timeout, fallback e consultas somente leitura permanecem.

## Testes
A suíte `tests/swiri-3.8.3-assistant.test.mjs (suíte de contrato mantida por compatibilidade histórica)` foi ampliada para verificar:
- comparação do proprietário com o usuário autenticado;
- consulta explícita de associação em `swiri_workspace_members`;
- rejeição de workspace inválido ou não associado;
- comportamento fail-closed;
- ausência de uso de `service_role`.

Os testes estáticos não substituem o teste integrado com duas contas reais em workspaces distintos. A implantação e o teste com JWTs reais continuam pendentes até publicação da função e execução no projeto Supabase. A aprovação dos testes estáticos não altera esse estado.

## Estado
Correção implantada no Supabase, Edge Function `swiri-assistant` versão 14, ativa e com `verify_jwt=true`. A migração de correção RLS foi aplicada. Testes transacionais no PostgreSQL com contexto JWT simulado confirmaram isolamento de leitura entre workspaces e acesso de membro apenas ao workspace vinculado. O teste HTTP ponta a ponta com duas sessões reais e a publicação do frontend no GitHub Pages ainda exigem validação separada.
