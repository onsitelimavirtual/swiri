# SWIRI — criação segura de workspaces (3.10.1)

## Entrega nesta branch

- Botão **＋ Novo workspace** no cabeçalho, habilitado somente após autenticação.
- Formulário modal com nome obrigatório e limite de 3 a 80 caracteres.
- Criação pelo contrato já utilizado pelo frontend para provisionar o workspace inicial: `POST /functions/v1/swiri-api/workspace`, com JWT da sessão.
- Após a resposta, o frontend relê `swiri_workspaces` sob o mesmo cliente Supabase/JWT e só seleciona o registro se ele estiver visível para a conta.
- Se a API falhar, o registro não vier válido ou o workspace não aparecer na consulta autorizada, o workspace atual permanece selecionado e a interface apresenta erro.
- O seletor continua sendo a única fonte do workspace ativo para os módulos existentes; o evento de troca continua chamando `load()`.

## Limite de auditoria e segurança

O repositório contém o consumidor do endpoint `swiri-api/workspace`, mas não contém a implementação dessa Edge Function. Por isso, esta entrega não presume nem altera o comportamento interno de criação, owner, membership ou RLS.

A seleção pós-criação é condicionada à leitura autorizada via JWT. O código não escreve diretamente em `swiri_workspace_members`, não usa `service_role`, não modifica policies e não concede permissões.

## Não incluído nesta etapa

- Convites por e-mail e inclusão/remoção de membros.
- Alteração de papéis (Owner/Admin/Analyst/Viewer).
- Transferência de propriedade, exclusão ou arquivamento de workspace.
- Testes integrados com duas ou mais contas reais.

Essas funções exigem inspeção e alteração coordenada da implementação real do backend `swiri-api`, das tabelas e das políticas RLS. A função backend não está presente neste repositório; criar endpoints ou grants por suposição seria inseguro.

## Testes

A suíte `tests/swiri-workspaces-create.test.mjs` verifica:
- presença do botão e do formulário;
- uso do endpoint autenticado existente;
- releitura do workspace com o JWT do usuário;
- seleção somente após confirmação de visibilidade;
- indisponibilidade sem sessão;
- ausência de escrita direta em membership ou credencial administrativa no frontend.

Os testes estáticos não substituem o teste ponta a ponta no projeto Supabase. A validação de owner_id e da associação inicial precisa ser feita na implementação/deploy real do endpoint.
