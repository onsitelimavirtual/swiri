# SWIRI 3.11 — Catálogo de casos de uso

**Data:** 12/12/2026 · **Status:** especificação documental da versão candidata  
**Público:** produto, engenharia, QA, segurança, implantação e clientes-piloto.

> Os casos de uso abaixo descrevem funções observadas/documentadas e seus limites. Um caso de uso descrito não significa que foi homologado em ambiente real. A versão 3.11 permanece candidata; produção de referência: 3.10.1.

## 1. Atores

| Ator | Responsabilidade / limite |
|---|---|
| Owner | Proprietário do workspace; administração principal |
| Admin | Administração operacional conforme políticas |
| Analyst | Análise de eventos, regras, incidentes e evidências |
| Viewer | Consulta conforme permissões |
| Fonte integrada | Sistema externo autorizado que envia eventos |
| Operador SWIRI | Responsável pela operação da plataforma, conforme contrato |
| Serviço backend | Edge Functions e banco; executa validações server-side |

## 2. Casos de uso por domínio

### UC-01 — Autenticar usuário
**Ator:** usuário.  
**Pré-condições:** conta válida e provedor de autenticação disponível.  
**Fluxo:** usuário inicia login; Supabase Auth valida credenciais/provedor; sessão JWT é entregue ao cliente; frontend mantém sessão conforme configuração.  
**Exceções:** sessão inválida/expirada, provedor indisponível, falha OAuth.  
**Aceite:** somente sessão válida acessa operações protegidas.  
**Limite:** MFA suficiente e proteção contra senhas vazadas constam como pendências de configuração do projeto.

### UC-02 — Criar workspace
**Ator:** usuário autenticado.  
**Pré-condições:** sessão válida; nome entre 3 e 80 caracteres.  
**Fluxo:** frontend chama `POST /functions/v1/swiri-api/workspace` com JWT; backend valida usuário; cria workspace com owner autenticado; cria associação inicial owner; registra auditoria; frontend relê sob o mesmo JWT e seleciona somente se visível.  
**Exceções:** API falha, resposta inválida ou registro não visível.  
**Aceite:** criação e seleção confirmadas pela leitura autorizada.  
**Limite:** gestão completa de membros, convites e transferência de propriedade não está incluída no escopo descrito.

### UC-03 — Selecionar workspace
**Ator:** usuário autenticado.  
**Fluxo:** usuário seleciona workspace listado; frontend atualiza contexto e recarrega dados dos módulos.  
**Aceite:** dados apresentados pertencem ao workspace selecionado.  
**Limite:** isolamento real entre contas distintas exige teste autenticado adicional.

### UC-04 — Gerenciar inventário de ativos
**Ator:** owner/admin/analyst conforme política.  
**Fluxo:** registrar ativo, atributos, criticidade, ambiente e exposição; consultar inventário; relacionar dependências quando houver evidência.  
**Aceite:** registro associado ao workspace e acessível apenas a membros autorizados.  
**Limite:** não equivale a descoberta automática universal nem CMDB sincronizada.

### UC-05 — Configurar integração e credencial
**Ator:** owner/admin.  
**Fluxo:** cadastrar fonte; backend emite token aleatório; token é apresentado para configuração externa; hash é armazenado no backend; owner/admin pode revogar.  
**Aceite:** credencial vinculada a integração e workspace; token completo não fica disponível para leitura posterior.  
**Limite:** cada conector requer teste ponta a ponta, escopo mínimo e processo seguro de rotação.

### UC-06 — Ingerir evento de fonte externa
**Ator:** fonte integrada.  
**Pré-condições:** integração ativa e credencial válida.  
**Fluxo:** fonte envia evento; backend valida token, vínculo, estado, formato, limites e janela temporal; deduplica quando há identificador externo; persiste evento e atualiza sinais de integração.  
**Exceções:** token inválido/revogado, payload excede limite, rate limit, evento fora da janela ou duplicado.  
**Aceite:** evento aceito/rejeitado com resultado observável e sem exposição de segredo.  
**Limite:** ingestão é por fonte homologada; não é coleta universal automática.

### UC-07 — Validar regras em modo somente leitura
**Ator:** owner/admin/analyst.  
**Fluxo:** invocar `swiri-analyze / validate_rules`; backend avalia estrutura e condições; fixtures positivas/negativas rodam em memória; eventos reais são amostrados para diagnóstico; retorna regras sem amostra, amostras sem correspondência e correspondências observadas.  
**Aceite:** fixtures não são persistidas como telemetria, detecções ou baseline; nenhum efeito destrutivo.  
**Limite:** correspondência observada não representa precisão, recall nem eficácia contra ataques.

### UC-08 — Detectar evento por regra
**Ator:** serviço backend.  
**Fluxo:** evento persistido é avaliado contra regras habilitadas e versionadas; regra correspondente pode gerar detecção com referência à evidência.  
**Aceite:** resultado rastreável à regra e evento de origem.  
**Limite:** motor determinístico não identifica ameaças fora da cobertura de fontes e regras; score é priorização, não probabilidade.

### UC-09 — Investigar detecção e incidente
**Ator:** analyst/owner/admin.  
**Fluxo:** consultar detecção, revisar evento e evidência, classificar, registrar incidente, atribuir responsável e acompanhar estado.  
**Aceite:** alterações relevantes ficam auditáveis.  
**Limite:** não substitui investigação forense completa nem equipe de resposta.

### UC-10 — Consultar análise de dependências/impacto
**Ator:** analyst/owner/admin.  
**Fluxo:** consultar ativos e relações cadastradas; executar simulação de impacto a partir do grafo disponível.  
**Aceite:** resultado identifica relações e evidências usadas.  
**Limite:** não é Digital Twin sincronizado; relações sem proveniência adequada devem permanecer inconclusivas.

### UC-11 — Consultar baseline comportamental (UEBA)
**Ator:** analyst/owner/admin.  
**Fluxo:** consultar perfis e observações por workspace; distinguir warming, stale e mature quando suportado.  
**Critério candidato UEBA 2.0:** 100 eventos atribuídos, 7 dias de observação, 5 dias ativos e 30 buckets de 10 minutos, na janela de 14 dias.  
**Limite:** implementação 2.0 está em revisão e não deve ser presumida implantada em produção. Atribuição desconhecida não é humana; correspondência textual de ator não comprova identidade; score de frequência não é probabilidade de ameaça.

### UC-12 — Consultar assistente
**Ator:** usuário autenticado autorizado.  
**Fluxo:** pergunta contextual; backend consulta apenas dados permitidos do workspace; resposta resume fatos e limitações.  
**Aceite:** não expõe dados de outro workspace; deve abster-se quando não há evidência.  
**Limite:** copiloto read-only; não toma decisões nem executa ações externas.

### UC-13 — Gerir playbook assistido
**Ator:** analyst propõe; owner/admin aprova conforme política.  
**Fluxo:** consultar roteiro; registrar aprovação/decisão; documentar execução manual e evidências.  
**Aceite:** decisão auditada e sem execução remota implícita.  
**Limite:** modo `manual_only`; aprovação não executa comandos externos.

### UC-14 — Executar QA Evidence-Driven
**Ator:** owner/admin/analyst.  
**Fluxo:** executar verificações; cada item recebe passed, failed ou blocked; resultado é exibido e, quando sessão/workspace permite, persistido no histórico.  
**Aceite:** ausência de evidência resulta em blocked, não em passed; zero falhas e zero bloqueios são necessários para status geral passed.  
**Limite:** QA automatizado não substitui pentest, isolamento multiusuário real, restore, validação de fonte nem auditoria independente.

### UC-15 — Exportar relatório operacional
**Ator:** usuário autorizado.  
**Fluxo:** gerar JSON, CSV ou visualização para impressão/PDF a partir dos registros carregados no workspace.  
**Aceite:** relatório identifica workspace, horário e versão, e apresenta limitações.  
**Limite:** exportação local pode ser parcial e não representa extração integral do banco.

### UC-16 — Consultar saúde e trilha de auditoria
**Ator:** owner/admin/analyst conforme acesso.  
**Fluxo:** consultar estado de integrações, últimos eventos, indicadores de operação e trilha.  
**Aceite:** registros são associados ao workspace e origem conhecidos.  
**Limite:** não equivale a monitoramento 24x7, SLO contratado ou SOC gerenciado.

## 3. Matriz resumida de permissões

| Função | Owner | Admin | Analyst | Viewer |
|---|---:|---:|---:|---:|
| Consultar workspace | Sim | Sim | Sim | Sim |
| Criar workspace | Conforme fluxo autenticado | Conforme política | Conforme política | Conforme política |
| Gerir membros/credenciais | Owner | Limitado pela política | Não presumir | Não |
| Analisar eventos/QA | Sim | Sim | Sim | Consulta, se autorizada |
| Alterar regras/ativos | Conforme política | Conforme política | Conforme política | Não |
| Aprovar playbook | Conforme política | Conforme política | Não presumir | Não |

A matriz é indicativa; a autorização efetiva é definida por policies RLS e verificações server-side implantadas. Não usar esta tabela como substituto de teste de autorização.

## 4. Requisitos transversais

- Identidade autenticada e autorização no backend.
- Isolamento por workspace em consultas, gravações e Edge Functions.
- Minimização de dados e proteção de credenciais.
- Registro de ações relevantes e proveniência de evidências.
- Estados de QA explícitos e sem aprovação artificial.
- Erros compreensíveis sem revelar segredos ou dados internos.
- Acessibilidade e usabilidade móvel, incluindo rolagem e tabelas largas.

## 5. Cenários mínimos de aceite

1. Usuário A não lê nem altera dados do workspace B.
2. Credencial revogada deixa de permitir ingestão.
3. Reenvio do mesmo evento externo não duplica registro quando há chave de deduplicação.
4. Payload inválido ou excessivo é rejeitado.
5. Fixture positiva corresponde e fixture negativa não corresponde.
6. Evento real sem amostra compatível mantém regra como não verificada.
7. Baseline abaixo dos limites permanece em aquecimento.
8. Aprovação de playbook não executa comando.
9. Relatório explicita escopo dos registros exportados.
10. Restauração de backup é demonstrada em ambiente isolado.

---
**Status:** catálogo atualizado para a versão candidata 3.11; casos de uso de UEBA 2.0 e ajustes recentes permanecem condicionados à confirmação de implantação e homologação.
