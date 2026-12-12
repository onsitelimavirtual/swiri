# SWIRI 3.11 — Relatório técnico

**Data de atualização:** 12/12/2026  
**Versão documental:** 3.11-candidate  
**Produto:** SWIRI — Security Web Intelligent Response Interface  
**Responsável autoral informado no repositório:** Nailson Lima  
**Contato do projeto:** onsite.limavirtual@gmail.com

> **Situação desta documentação:** atualização técnica da versão candidata 3.11. Não constitui declaração de release em produção, certificação, pentest, laudo de conformidade ou autorização comercial. A versão de produção de referência permanece 3.10.1 até conclusão dos gates de release e publicação.

## 1. Resumo executivo

O SWIRI é uma plataforma web de operações de segurança cibernética orientada a evidências. Reúne gestão de workspaces, inventário de ativos, integrações de telemetria, ingestão autenticada, regras determinísticas, detecções, incidentes, evidências, trilhas de auditoria, análise de dependências, recursos comportamentais em evolução, assistente de consulta e playbooks sujeitos a aprovação humana.

A proposta comercial tecnicamente defensável é posicioná-lo como **plataforma de gestão, triagem e inteligência operacional assistida**, não como EDR, SIEM universal, SOAR autônomo, serviço de resposta gerenciada ou sistema de prevenção garantida.

## 2. Estado da versão e evidências

| Componente | Estado conhecido | Limite / evidência ainda necessária |
|---|---|---|
| Console web | Publicado em GitHub Pages; baseline 3.10.1 | 3.11 está em revisão, não presumir publicação |
| Identidade | Supabase Auth; sessão JWT | Testes completos de recuperação, revogação e MFA |
| Banco | PostgreSQL no Supabase, domínio SWIRI com tabelas `swiri_*` | Reconciliação integral de migrations para reconstrução do zero |
| Isolamento | RLS, owner e papéis de workspace | Teste autenticado multi-conta/multi-workspace ainda pendente |
| API de workspace | `swiri-api` v9 ativa, JWT obrigatório; criação autenticada | Fluxos adicionais de gestão de membros/transferência não incluídos |
| Ingestão | `swiri-ingest` com tokens próprios por integração | Homologar cada fonte ponta a ponta, incluindo replay, revogação e limites |
| Análise | `swiri-analyze`, regras determinísticas | Dataset rotulado e métricas operacionais por fonte/regra |
| Inteligência comportamental | UEBA 2.0 proposta em revisão de código | Migration, Edge Function e validação operacional devem ser confirmadas antes de tratar como produção |
| Correlação | Correlação exploratória com evidência disponível | Não implica causalidade nem identidade verificada |
| Playbooks | Fluxo assistido, modo `manual_only` | Aprovação não executa comandos externos |
| Relatórios | Exportação local JSON/CSV e impressão/PDF | Escopo limitado aos registros carregados no cliente |
| QA | Estados passed/failed/blocked e histórico | Bloqueios por falta de evidência impedem homologação |
| Segurança de supply chain | Workflows de scanner/SBOM no repositório | Confirmar resultado de cada execução e tratar achados |
| Continuidade | Runbook documentado | Backup/restore real, RPO/RTO medidos e revisados pendentes |

## 3. Arquitetura técnica observada

- **Frontend:** aplicação web estática hospedada em GitHub Pages, branch `portfoliolimavirtual`.
- **Autenticação:** Supabase Auth; o cliente envia JWT do usuário para operações autenticadas.
- **Persistência:** PostgreSQL/Supabase, com tabelas de domínio `swiri_*` e Row Level Security.
- **Backend:** Supabase Edge Functions, entre elas `swiri-api`, `swiri-ingest`, `swiri-analyze`, `swiri-intelligence`, `swiri-correlate`, `swiri-ops`, `swiri-assistant` e `swiri-public`.
- **Segredos:** chave de serviço deve permanecer no backend; credenciais de integração são emitidas para uso específico e o token completo não deve ser persistido no frontend.
- **Observabilidade:** telemetria, trilhas de auditoria, histórico de QA e estado de integrações.
- **Entrega contínua:** GitHub Actions para QA de contrato/frontend, telemetria, scanner e verificações estáticas.

A arquitetura é serverless e gerenciada. A disponibilidade final depende dos serviços de terceiros, de suas regiões, planos, limites e configurações.

## 4. Fluxo operacional

1. Usuário autentica-se no Supabase Auth.
2. Usuário seleciona ou cria workspace autorizado.
3. Owner/admin configura ativos, regras e integrações.
4. Fonte externa envia evento com credencial própria da integração.
5. Backend valida credencial, vínculo, estado, tamanho, janela temporal e limites; aplica deduplicação quando suportada.
6. Eventos persistidos podem ser avaliados pelo motor determinístico.
7. Detecções e evidências são disponibilizadas para triagem.
8. Analista investiga, registra incidente ou recomenda ação.
9. Playbooks apoiam o procedimento, mas execução permanece manual.
10. QA e relatórios exibem evidências e lacunas no escopo do workspace.

## 5. Segurança e proteção de dados

Controles identificados na documentação e auditorias anteriores:
- autenticação por JWT para funções protegidas;
- RLS e políticas de acesso por workspace;
- papéis owner/admin/analyst/viewer;
- credenciais de integração armazenadas por hash no backend;
- separação de credenciais administrativas do navegador;
- validação de payload, limites e rate limiting em rotas específicas;
- trilha de auditoria com hash encadeado e restrições de alteração por caminhos normais;
- HTTPS e cabeçalhos de não cache para respostas sensíveis;
- execução de playbooks sem automação externa.

**Avisos de segurança ainda registrados no Supabase:** opções de MFA insuficientes e proteção contra senhas vazadas desabilitada. São alertas do projeto compartilhado e exigem avaliação de impacto antes de alteração.

Controles não comprovados por esta documentação: pentest independente, ausência de vulnerabilidades, isolamento multiusuário integral, restauração testada, backup imutável, RPO/RTO, conformidade formal e certificação.

## 6. UEBA 2.0 — política proposta em revisão

A proposta de maturidade separa maturidade estatística de status técnico de perfil. Critérios mínimos planejados:
- pelo menos 100 eventos atribuídos;
- observação de pelo menos 7 dias;
- pelo menos 5 dias ativos;
- pelo menos 30 intervalos ativos de 10 minutos;
- janela móvel de até 14 dias;
- segmentação por tipo de ator (humano, serviço, bot, desconhecido).

A classificação desconhecida não deve ser presumida como humana. Correlação por identificador textual não comprova identidade. A pontuação atualmente descrita é desvio de frequência, não probabilidade de ameaça. Não usar UEBA 2.0 como recurso de produção até confirmar migration, função implantada, testes e evidência real.

## 7. Limites e riscos conhecidos

- Cobertura depende das fontes efetivamente integradas e homologadas.
- Eventos de desenvolvimento/automação não representam necessariamente telemetria de segurança diversificada.
- Ausência de detecção não prova ausência de ameaça.
- Fixtures em memória validam lógica de comparação, não eficácia contra ataques.
- Scores heurísticos não são probabilidades calibradas.
- Relações de dependência cadastradas não constituem réplica sincronizada do ambiente.
- Relatórios representam os dados carregados no workspace e podem não abranger todo o banco.
- Collector permanece piloto; não declarar serviço/daemon universal, fila local durável, instalador assinado ou proteção anti-tamper sem comprovação.
- Não há SLA, disponibilidade mínima, RTO/RPO ou suporte comercial formal estabelecidos por esta documentação.

## 8. Plano de homologação

1. Fechar CI da versão candidata e revisão de código.
2. Aplicar migration de UEBA somente após revisão e plano de rollback.
3. Implantar Edge Function compatível e validar autenticação/RPC.
4. Executar testes positivos e negativos com pelo menos três contas/workspaces.
5. Homologar uma fonte externa com eventos benignos e eventos de segurança autorizados.
6. Medir cobertura, precisão, recall, falsos positivos/negativos e latência por fonte/regra.
7. Executar pentest independente e reteste.
8. Executar backup e restauração em ambiente isolado, medindo RPO/RTO.
9. Resolver MFA e proteção contra senhas vazadas com plano de adoção.
10. Formalizar DPA, retenção, suboperadores, transferências, contrato, SLA, suporte e onboarding.
11. Publicar release somente após aprovação dos gates técnicos, operacionais e comerciais.

## 9. Parecer

**Parecer de engenharia:** núcleo funcional documentado e versão 3.11 em evolução controlada.  
**Parecer operacional:** homologação pendente de evidências reais e testes multi-conta.  
**Parecer comercial:** não liberar como produto de segurança plenamente homologado. Pode-se planejar piloto controlado, com escopo, limitações, responsabilidades e condições contratuais explícitas, após aprovação jurídica e operacional.

---
Documento técnico de referência. Atualizar quando migrations, funções, infraestrutura, integrações ou resultados de QA forem efetivamente alterados.
