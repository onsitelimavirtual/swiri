# SWIRI 3.9.2 — remediação e homologação multi-conta

## Correções e controles desta revisão

- Gerador do relatório operacional atualizado para schema 3.9.2.
- Metadados explícitos `application_version` e `report_generator` no JSON do relatório.
- Tabelas do relatório com rolagem horizontal em telas estreitas.
- Identificação visível do módulo Evidence & Resilience atualizada para 3.9.2.
- Cache-buster do Assistente atualizado para evitar reutilização de script anterior.
- Teste de isolamento ampliado de duas para três contas distintas.

## Teste de isolamento entre três contas

O arquivo `tests/swiri-tenant-isolation.mjs` realiza consultas autenticadas de leitura com três usuários e três workspaces distintos. Ele verifica:

- JWTs com três subjects diferentes;
- três UUIDs de workspace distintos;
- leitura do próprio workspace;
- ausência de leitura dos outros dois workspaces;
- ausência de leitura de linhas alheias nas 17 tabelas com escopo de workspace.

Variáveis necessárias:

- `SUPABASE_URL`
- `SUPABASE_ANON_KEY`
- `SWIRI_USER_A_JWT`, `SWIRI_USER_A_WORKSPACE`
- `SWIRI_USER_B_JWT`, `SWIRI_USER_B_WORKSPACE`
- `SWIRI_USER_C_JWT`, `SWIRI_USER_C_WORKSPACE`

Execução:

```bash
node tests/swiri-tenant-isolation.mjs
```

O script não grava nem altera dados. Ele exige três sessões autenticadas reais e três workspaces sem associação cruzada indevida.

## Limites

- A atualização do teste não significa que o teste foi executado. A execução depende dos três JWTs e IDs de workspace, que não devem ser enviados em mensagens nem registrados no repositório.
- A cobertura é de leitura via PostgREST. INSERT, UPDATE, DELETE, RPC, Edge Functions, Storage e limites de papéis administrativos precisam de testes separados, com registros descartáveis.
- Não foi ativado `FORCE ROW LEVEL SECURITY`: isso requer revisão de proprietários, funções `SECURITY DEFINER` e fluxos administrativos.
- Não foram alteradas tabelas, registros de usuários, workspaces, credenciais ou dados de produção.
- Chave `sb_publishable` presente no frontend é uma chave publicável do Supabase, não uma chave `service_role`. A proteção depende de RLS e autorização no backend.

## Higienização documental

- README alinhado à versão do frontend 3.9.2; notas 3.8.4 preservadas como histórico, não como estado atual.
- Nomes internos legados como `swiri38` e `s38` foram mantidos nesta etapa porque são seletores/IDs funcionais referenciados pelo módulo; renomeá-los sem refatoração coordenada pode quebrar a interface.

## Status

Correções de documentação e teste preparadas na branch `portfoliolimavirtual`. A homologação real das três contas permanece pendente até executar os testes com três sessões autenticadas e validar também operações de escrita e funções backend.
