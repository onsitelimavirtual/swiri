# SWIRI 3.11 — Arquitetura de software e infraestrutura

**Atualização:** 12/12/2026  
**Status:** arquitetura observada + evolução candidata documentada  
**Ambiente de produção de referência:** SWIRI 3.10.1

## 1. Visão arquitetural

O SWIRI utiliza arquitetura web serverless, com frontend estático, identidade e persistência gerenciadas, funções backend e automações de CI. O domínio de dados é separado logicamente por tabelas com prefixo `swiri_` dentro do projeto Supabase compartilhado.

```mermaid
flowchart TB
  U[Usuário / Navegador] --> GH[GitHub Pages - Console]
  GH --> AUTH[Supabase Auth - JWT]
  GH --> API[Supabase Edge Functions]
  API --> PG[(PostgreSQL / Supabase)]
  EXT[Fontes externas autorizadas] --> ING[swiri-ingest]
  ING --> PG
  PG --> ANA[swiri-analyze - regras]
  PG --> INT[swiri-intelligence - UEBA / análise]
  PG --> COR[swiri-correlate]
  GH --> ASST[swiri-assistant - consulta]
  GH --> OPS[swiri-ops - playbooks]
  OPS --> PG
  PG --> AUD[Auditoria / QA / Relatórios]
  CI[GitHub Actions] --> QA[Contract QA / Frontend QA / Scanner]
  QA --> GH
```

O diagrama é lógico e não representa topologia física, redundância multi-região ou garantias de disponibilidade.

## 2. Camadas

### 2.1 Apresentação
- Aplicação HTML/CSS/JavaScript hospedada em GitHub Pages.
- Console responsivo com navegação por módulos.
- Sessão Supabase compartilhada entre console e módulos auxiliares.
- Interface de QA, histórico, indicadores, relatórios e documentação.
- A candidata 3.11 ajusta rótulos, relatório, cache-busting e rolagem móvel do QA; não está publicada até merge e deploy.

### 2.2 Identidade e autorização
- Supabase Auth emite e valida JWT.
- Frontend usa chave publicável/anon para inicializar cliente; operações privilegiadas não devem usar service role no navegador.
- Edge Functions protegidas validam JWT e papel no workspace.
- RLS aplica segregação lógica por workspace.
- Papéis descritos: owner, admin, analyst e viewer.
- A criação de workspace é feita por `swiri-api`, com associação inicial de owner.

### 2.3 Serviços backend
| Serviço | Responsabilidade documentada |
|---|---|
| `swiri-api` | Workspace, dashboard e operações principais |
| `swiri-ingest` | Provisionamento/revogação de credenciais e ingestão externa |
| `swiri-analyze` | Validação de regras e análise determinística |
| `swiri-intelligence` | Baselines comportamentais e análise de dependências |
| `swiri-correlate` | Correlação exploratória de sinais |
| `swiri-ops` | Playbooks e decisões assistidas |
| `swiri-assistant` | Consulta contextual read-only |
| `swiri-public` | Contador público com validação e rate limit |

A presença do serviço na arquitetura não significa que todos os seus recursos tenham homologação operacional independente.

### 2.4 Persistência
- PostgreSQL gerenciado pelo Supabase.
- Tabelas do domínio com prefixo `swiri_`.
- RLS e políticas por workspace.
- Tabelas de credenciais inacessíveis diretamente a `anon` e `authenticated`; acesso administrativo por backend.
- Auditoria com hash encadeado, conforme auditoria anterior.
- Histórico de QA e evidências operacionais.

**Atenção:** a auditoria anterior identificou que o diretório de migrations do repositório não contém toda a baseline e todas as migrations históricas presentes no banco. O repositório, isoladamente, não é uma fonte comprovadamente completa para reconstruir produção do zero. Reconciliar histórico antes de qualquer provisionamento novo.

## 3. Fluxo de dados

### 3.1 Autenticação e acesso
1. Navegador solicita autenticação.
2. Supabase Auth autentica usuário e emite JWT.
3. Frontend envia JWT às Edge Functions protegidas.
4. Backend valida sessão e autorização no workspace.
5. RLS restringe leitura/escrita conforme identidade e associação.

### 3.2 Ingestão
1. Owner/admin cadastra integração e provisiona credencial.
2. Token é exibido para configuração da fonte; backend mantém hash.
3. Fonte envia evento à rota de ingestão.
4. Backend valida token, integração, estado, payload, janela e limites.
5. Evento é deduplicado quando identificador externo está disponível.
6. Evento persistido fica disponível para análise e auditoria.

### 3.3 Análise e investigação
1. Motor avalia evento contra regras habilitadas.
2. Resultado e evidência são associados.
3. Analista revisa sinal, contexto do ativo e proveniência.
4. Incidente e ações são registrados conforme decisão humana.
5. Relatórios e QA resumem dados do workspace carregados.

## 4. UEBA 2.0 — desenho candidato

A evolução candidata define:
- limiar de 100 eventos atribuídos;
- janela móvel de 14 dias;
- pelo menos 7 dias de observação;
- pelo menos 5 dias ativos;
- pelo menos 30 buckets ativos de 10 minutos;
- separação de atores humanos, serviços, bots e desconhecidos;
- correlação multiorigem restrita a mesmo identificador textual, mesmo tipo de ator e janela temporal definida;
- proveniência/nível de garantia explícito;
- score interpretado como desvio de frequência, não probabilidade de ameaça.

A implementação correspondente requer migration, função backend e testes de compatibilidade. Até confirmar aplicação e deploy, tratar como desenho/código candidato, não arquitetura ativa em produção. Não presumir identidade real a partir de igualdade de strings.

## 5. Segurança por camada

| Camada | Controle | Estado / observação |
|---|---|---|
| Transporte | HTTPS | Utilizado pelos serviços gerenciados |
| Identidade | JWT/Supabase Auth | Implementado; endurecimento MFA pendente |
| Autorização | RLS + papel no workspace | Implementado; teste real multi-conta pendente |
| Segredos | Service role no backend; token de integração por hash | Não colocar secrets em frontend ou repositório |
| Ingestão | Validação de credencial/payload/limites | Homologar cada conector e cenários de replay |
| Persistência | RLS e trilha de auditoria | Backup/restore e retenção precisam de prova |
| CI/CD | Workflows de QA e scanner | Cada execução deve ser verificada no commit exato |
| Resposta | Playbooks `manual_only` | Sem execução externa automática |
| Privacidade | Minimização e papéis por operação | DPA, retenção e suboperadores pendentes |

### Alertas conhecidos
- Supabase Security Advisor: opções de MFA insuficientes.
- Supabase Security Advisor: proteção contra senhas vazadas desabilitada.
- A auditoria anterior também identificou necessidade de reconciliar migrations e realizar teste multi-conta, pentest e restore.

## 6. Infraestrutura e dependências

| Elemento | Provedor/tecnologia | Responsabilidade |
|---|---|---|
| Frontend | GitHub Pages | Distribuição estática |
| Código e CI | GitHub | Versionamento, PRs, workflows e scanner |
| Auth | Supabase Auth | Identidade, sessão e JWT |
| Banco | Supabase PostgreSQL | Persistência, RLS e dados operacionais |
| Backend | Supabase Edge Functions | APIs e processamento server-side |
| Fontes | Sistemas externos autorizados | Produção de eventos e sinais |

Custos dependem de planos, volume de eventos, armazenamento, execução de funções, tráfego, retenção, suporte e requisitos de disponibilidade. Não há estimativa financeira confiável sem volume, região, retenção, número de workspaces e plano contratado.

## 7. Continuidade, recuperação e operação

O runbook de backup/recuperação está documentado. Ainda é necessário comprovar:
- backup real e frequência;
- cópia externa e proteção contra alteração;
- restauração em staging isolado;
- integridade pós-restauração;
- RPO e RTO medidos;
- procedimento de rotação/revogação de credenciais;
- resposta a indisponibilidade de Supabase/GitHub e perda de integração.

## 8. Decisões arquiteturais e trade-offs

- **Serverless gerenciado:** reduz operação de infraestrutura própria, mas cria dependência de provedor e limites do plano.
- **RLS multi-tenant:** centraliza isolamento no banco; exige policies corretas e testes negativos.
- **Ingestão por token:** permite credenciais por integração; exige rotação, revogação, escopo e prevenção de replay.
- **Regras determinísticas:** são explicáveis e reproduzíveis; cobertura é limitada ao schema e aos eventos observados.
- **Assistência read-only:** reduz risco de ação não autorizada; não substitui analista.
- **Playbooks manuais:** evitam execução externa implícita; não equivalem a SOAR.
- **Relatório client-side:** facilita exportação; escopo é limitado aos registros carregados.

## 9. Requisitos para evolução segura

1. Versionar migrations completas e reconciliar com banco ativo.
2. Aplicar migration UEBA em janela controlada, mantendo compatibilidade/rollback.
3. Implantar Edge Function e verificar JWT/RPC e permissões.
4. Testar três contas e três workspaces, inclusive tentativas cruzadas de leitura/escrita.
5. Homologar fontes reais com payloads benignos e eventos de segurança autorizados.
6. Medir latência, limites, deduplicação, perda e replay.
7. Executar pentest e reteste.
8. Demonstrar restore e RPO/RTO.
9. Corrigir MFA e leaked password protection com plano de adoção.
10. Formalizar privacidade, retenção, contratos, suporte e SLA.

## 10. Conclusão

A arquitetura implementada oferece uma base coerente para gestão e triagem de operações de segurança, com frontend estático, backend gerenciado, persistência PostgreSQL, RLS, ingestão autenticada e análise determinística. A versão candidata 3.11 documenta uma evolução de consistência de QA, relatório, experiência móvel e UEBA 2.0. A evolução comportamental não deve ser considerada produção até confirmação de migration e deploy. A arquitetura não demonstra, por si só, alta disponibilidade, proteção autônoma, cobertura universal, certificação ou prontidão comercial plena.

---
Fim da especificação arquitetural 3.11-candidate.
