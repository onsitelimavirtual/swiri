# SWIRI — consolidação de sessão Supabase (branch limpa)

## Escopo desta entrega

Esta branch parte diretamente da branch principal `portfoliolimavirtual`, sem trazer o histórico divergente do PR #4.

- Cria `swiri-supabase.js` como módulo único de configuração e instância Supabase.
- Faz o frontend principal, Evidence & Resilience e Assistente importarem a mesma instância.
- Preserva a chave de armazenamento `swiri-auth-v1`, persistência, renovação automática, detecção do retorno OAuth e fluxo PKCE.
- Mantém o envio do JWT de sessão na chamada autenticada ao Assistente.
- Adiciona teste de contrato para impedir que os três módulos voltem a criar clientes Supabase independentes.

## Auditoria do problema 403

A inspeção do código atual da Edge Function `swiri-assistant` confirma que ela:

1. valida o Bearer token com `auth.getUser()`;
2. valida o formato UUID de `workspace_id`;
3. consulta `swiri_workspaces` sob o JWT recebido;
4. autoriza o proprietário por `owner_id`;
5. para outros usuários, exige associação explícita em `swiri_workspace_members`;
6. mantém as consultas de contexto sob o mesmo JWT, portanto sujeitas a RLS.

A resposta 403 atual agrega situações diferentes (workspace não encontrado/visível, associação ausente ou erro na consulta de membership). O código disponível não permite afirmar qual dessas condições ocorreu no ambiente de produção. Esta branch não remove nem enfraquece essas verificações.

## Validação

- Comparação da branch: criada a partir do head atual de `portfoliolimavirtual`; sem commits atrasados ou divergência.
- Teste de contrato adicionado: verifica que os três módulos importam a mesma instância e que as opções OAuth existentes permanecem.
- CI: ainda precisa executar os workflows do GitHub nesta branch.
- Google OAuth real: precisa ser validado em navegador após publicação controlada.
- 403 do Assistente: permanece pendente de teste autenticado com o ID real do workspace e diagnóstico do resultado da consulta de membership.
- Isolamento entre três contas/workspaces: continua pendente de execução com três JWTs reais e workspaces distintos.

## Salvaguardas

Nenhuma migration, tabela, política RLS, ACL, credencial, segredo, usuário, workspace ou dado de produção foi alterado. Nenhuma Edge Function foi implantada. Nenhuma alteração foi feita diretamente na branch principal.

## Critério de conclusão

Não mesclar/publicar como versão homologada até:
- CI aprovado;
- Google OAuth e persistência de sessão verificados;
- Assistente respondendo com workspace autorizado;
- tentativa de acesso a workspace alheio retornando negação;
- teste autenticado de isolamento multi-tenant concluído;
- QA completo sem bloqueios não justificados.

**Status desta entrega: correção de arquitetura de sessão preparada em branch isolada; homologação de produção pendente.**
