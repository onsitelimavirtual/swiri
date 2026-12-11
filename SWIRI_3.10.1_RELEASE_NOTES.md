# SWIRI 3.10.1 — Release Candidate / QA hardening

Data: 11/12/2026

## Alterações
- Compartilhamento de uma única instância Supabase entre console, Evidence & Resilience e Assistente, preservando o contrato de sessão OAuth/PKCE existente.
- Interface de criação de workspace autenticada, usando o endpoint existente e validando a visibilidade do workspace pelo JWT antes de selecioná-lo.
- Proteção contra repetição cega de criação quando a API aceitou a solicitação, mas a confirmação de visibilidade falhou.
- QA Evidence-Driven identificado como 3.10.1, alinhando botão, suite persistida e relatório operacional.
- QA não aprova inventário vazio de integrações; grafo só passa quando existe relação e todas têm evidência forte.
- Histórico exibe identificador curto por execução e mantém execuções distintas, sem apagar registros históricos.
- Workflow de contrato inclui os testes de cliente Supabase compartilhado, criação de workspace e critérios de QA; frontend QA também roda em pull requests.

## Salvaguardas
- Nenhuma alteração direta em tabelas de membership, papéis, RLS, ACL ou credenciais.
- Nenhuma migration ou deploy de Edge Function nesta entrega.
- Nenhum evento sintético é promovido a evidência real.
- Nenhuma mudança de severidade, detecção ou ação operacional automática.

## Validação e estado
- A validação estática do frontend e a suíte de contratos precisam estar verdes no GitHub Actions antes do merge.
- O QA operacional continua dependendo dos dados reais do workspace. Integrações ativas, detecções persistidas, cobertura por regra, baseline madura e grafo verificado não podem ser fabricados para zerar bloqueios.
- Teste de isolamento com três JWTs reais e três workspaces, OAuth real, pentest independente e teste de backup/restauração ainda não são substituídos por testes estáticos.
- A implementação backend de `swiri-api/workspace` não está no repositório; owner_id, membership inicial e autorização da criação precisam de verificação no projeto Supabase.

**Classificação desta entrega:** Release Candidate 3.10.1 com hardening de QA. Não declarar homologação operacional integral nem prontidão comercial até que todos os bloqueios e controles externos sejam comprovados.
