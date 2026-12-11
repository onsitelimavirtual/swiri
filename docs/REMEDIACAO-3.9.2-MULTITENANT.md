# SWIRI 3.9.2 — correções e homologação multi-tenant

## Correções incluídas
- Gerador do relatório operacional atualizado de schema 3.4 para 3.9.2.
- Metadados explícitos `application_version` e `report_generator` incluídos no JSON do relatório.
- Tabelas do relatório com rolagem horizontal própria em telas estreitas.
- Identificação visível do módulo Evidence & Resilience atualizada de 3.8 para 3.9.2.
- Cache-buster do assistente atualizado para evitar reutilização do script anterior.

## Teste de isolamento entre duas contas
Foi incluído `tests/swiri-tenant-isolation.mjs`. Ele executa somente consultas de leitura autenticadas, sem alterar dados.

Variáveis necessárias:
- `SUPABASE_URL`
- `SUPABASE_ANON_KEY`
- `SWIRI_USER_A_JWT`
- `SWIRI_USER_A_WORKSPACE`
- `SWIRI_USER_B_JWT`
- `SWIRI_USER_B_WORKSPACE`

A normalização da URL base do Supabase remove uma barra final sem depender de expressão regular.

Execução:
```bash
node tests/swiri-tenant-isolation.mjs
```

Critério: cada usuário deve conseguir consultar seu próprio workspace e receber arrays vazios ao consultar o workspace alheio em todas as tabelas testadas.

## Limites desta homologação
- O teste exige dois JWTs reais, de usuários distintos, e dois workspaces sem associação cruzada.
- A execução do script não foi realizada nesta entrega porque os JWTs das duas contas não foram fornecidos no ambiente de execução.
- O teste cobre leitura. Escrita, atualização e exclusão devem ser verificadas separadamente com registros descartáveis e contas de teste.
- Não foram alteradas tabelas, registros de usuários, workspaces ou credenciais existentes.
- A ativação de FORCE ROW LEVEL SECURITY não foi feita: exige análise de papéis proprietários, funções SECURITY DEFINER e fluxos administrativos para evitar regressões.

## Status
Correções de código publicadas na branch `portfoliolimavirtual`. A homologação multi-conta permanece pendente até executar o teste com as duas sessões autenticadas.
