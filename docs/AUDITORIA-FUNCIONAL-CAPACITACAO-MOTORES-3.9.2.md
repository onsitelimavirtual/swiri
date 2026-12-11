# SWIRI 3.9.2 — Auditoria funcional e plano de capacitação dos motores

Data: 11/12/2026  
Repositório: `onsitelimavirtual/swiri`  
Branch: `portfoliolimavirtual`  
Backend: Supabase `xacuawtdrdqjoyxmkykg`  
Escopo: inspeção do frontend, contratos de teste existentes e Edge Functions implantadas. Esta revisão é estática e de configuração; não equivale a pentest, ensaio de campo, validação de eficácia ou homologação comercial.

## 1. Parecer executivo

O SWIRI já possui um núcleo útil para gestão de operações de segurança: autenticação, workspaces, inventário, ingestão autenticada, regras determinísticas, detecções, incidentes, decisões, auditoria e playbooks manuais. A maturidade dos motores analíticos é desigual.

**Decisão:** preservar o núcleo e especializar cada motor dentro de um contrato verificável. O produto deve ser apresentado como plataforma de gestão e inteligência operacional assistida. Não há evidência suficiente para qualificá-lo como EDR, SIEM universal, SOAR autônomo, UEBA maduro ou Digital Twin sincronizado.

A auditoria não encontrou justificativa para substituir indiscriminadamente os motores. Encontrou motivos para restringir alegações, reduzir exposição de dados e exigir avaliações específicas por domínio.

## 2. Inventário e maturidade observada

| Motor | O que o código demonstra | Limite atual | Classificação |
|---|---|---|---|
| `swiri-api` | Autentica JWT, consulta vínculo/role de workspace e oferece operações de workspace, incidentes, ações, telemetria e dashboard | Usa service role após autenticação própria; depende de validação de todas as rotas, filtros e políticas. Testes reais multiusuário ainda pendentes | Núcleo operacional |
| `swiri-ingest` | Token aleatório de integração, hash SHA-256, vínculo com workspace, revogação, ingestão e deduplicação | Não há coluna de scopes na estrutura de credenciais examinada. A rota `results` entrega coleções do workspace e inclui campos comportamentais internos; detecção é baseada em regras e score heurístico | Operacional com restrições |
| `swiri-analyze` | Dry-run de regras, fixtures positivas/negativas, amostragem de eventos, diagnóstico de cobertura e exclusão de sintéticos | Fixtures validam o comparador, não eficácia real. Sem corpus rotulado não se medem precisão, recall ou falsos positivos/negativos | Validador determinístico |
| `swiri-intelligence` | Baseline comportamental e simulação de propagação em grafo de dependências cadastradas | Amostra curta/em aquecimento não sustenta inferência; relações podem ser incompletas ou não verificadas; simulação não é réplica digital | Experimental/analítico |
| `swiri-correlate` | Agrupa eventos por referências pseudonimizadas e cria casos candidatos com snapshots de evidência | Agrupamento por entidade não prova causalidade, ataque ou identidade; exige janelas temporais, limiar explicável e avaliação rotulada | Exploratório |
| `swiri-assistant` | Contexto limitado ao workspace via JWT/RLS, instruções de somente leitura, separação fato/interpretação/recomendação e fallback de modelo | A instrução do prompt não é garantia. Precisa avaliação adversarial, proveniência por registro, abstenção testada e controle de dados não confiáveis | Copiloto assistivo |
| `swiri-ops` | Cria snapshots de playbooks, exige aprovação e fixa `execution_mode=manual_only` | Aprovação não executa comandos nem integra automaticamente com EDR/IAM/firewall | Fluxo manual controlado |
| `swiri-public` | Contador público com limite por IP e hash do endereço | Usa `cf-connecting-ip` ou `x-forwarded-for`; precisa validar confiança na cadeia de proxy para impedir spoofing | Serviço periférico |

## 3. Achados que exigem higienização

### P1 — escopo de token de integração

A tabela `swiri_integration_credentials` examinada não contém coluna de escopos. Portanto, a implementação não demonstra permissões granulares por coleção. A rota `results` consulta detecções, observações comportamentais, incidentes e ações no workspace associado ao token.

**Ação:** não anunciar scopes granulares. Definir o contrato atual como acesso de leitura limitado ao workspace e à lista explícita de campos autorizados. Na próxima alteração de backend, remover de respostas externas `actor_key` e `feature_vector`, salvo justificativa operacional, consentimento e escopo formal. A alteração deve ser coberta por teste de contrato e implantada após reconciliação entre fonte do repositório e função em produção.

### P1 — divergência entre fonte versionada e função implantada

A fonte versionada em `supabase/functions/swiri-ingest/index.ts` e o conteúdo obtido da Edge Function implantada não têm o mesmo tamanho/conteúdo. Isso impede tratar o repositório como fonte de verdade para um redeploy seguro.

**Ação:** reconciliar a versão implantada com o repositório, registrar hash, dependências e versão; só então alterar/deployar. Não substituir a função em produção com a cópia local sem diff integral.

### P1 — linguagem da interface

A interface ainda apresentava nomes como “Digital Twin Graph” e “UEBA Lite” sem qualificar suficientemente o caráter hipotético/experimental. Foram higienizadas as principais denominações visíveis no console:
- “Digital Twin Graph” → “Análise de impacto por dependências — simulação”.
- “UEBA Lite” → “Baseline comportamental experimental”.
- “Inteligência 3.3” → “Inteligência assistida”.

A alteração de interface não altera os algoritmos nem comprova maturidade adicional.

### P1 — assistente e conteúdo não confiável

O prompt já instrui o assistente a tratar registros como dados, não instruções, e a operar em somente leitura. Isso é positivo, mas não substitui testes de prompt injection, recuperação de contexto, ausência de evidência, conflito de fontes, dados incompletos e tentativa de obter informações de outro workspace.

**Ação:** implementar um conjunto de avaliação com respostas esperadas, referências aos registros usados, abstenção obrigatória quando faltarem evidências e teste de isolamento entre workspaces. O assistente não deve criar IDs, datas, severidades, contagens ou fatos ausentes.

### P2 — baseline comportamental

A política declarada exige 30 eventos atribuídos, 24 horas, 2 dias ativos e 6 buckets ativos de 10 minutos. O estado `warming` não pode gerar conclusão de normalidade nem score operacional confiável.

**Ação:** expor estado, amostra, janela, dias ativos, atributos utilizados e motivos de desvio. Não promover automaticamente observações a incidentes. Avaliar sazonalidade, drift, atores de serviço e dados insuficientes.

### P2 — correlação

Os casos são candidatos agrupados por entidade pseudonimizada. A associação não confirma causa nem ataque.

**Ação:** documentar janela temporal e algoritmo; preservar IDs dos eventos e proveniência; explicar por que os sinais foram agrupados; testar eventos benignos repetitivos, colisões, entidade compartilhada, eventos fora de ordem e duplicatas. Medir qualidade em corpus rotulado.

### P2 — análise de dependências

O grafo utiliza relações cadastradas e pesos/confianças definidos. A saída representa indisponibilidade hipotética, não impacto observado em tempo real.

**Ação:** distinguir relações confirmadas, inferidas e desconhecidas; mostrar cobertura do grafo e profundidade limitada; quando faltarem relações, retornar “evidência insuficiente”, nunca “sem impacto” como certeza.

### P2 — playbooks

O código fixa `manual_only` e registra proposta/decisão.

**Ação:** manter assim. Acrescentar responsável, pré-condições, evidência, checklist, resultado manual e rollback documentado. Não ativar execução remota sem adaptadores isolados, allowlist, aprovação reforçada, idempotência, timeout, rollback e testes de segurança.

## 4. Capacitação técnica por motor

1. **Ingestão e API:** contrato versionado; validação estrita de payload; autenticação, autorização e escopo; limites por credencial; deduplicação; replay controlado; revogação; métricas de latência/erro; testes multi-workspace.
2. **Detecção:** regras versionadas, condições não vacuosas, origem/tipo validados, fixtures positivas e negativas, corpus benigno/malicioso autorizado, explicação do match e métricas por fonte.
3. **UEBA:** baseline com estados explícitos, mínimo amostral, janelas e drift; sem classificar aquecimento como normalidade; revisão humana.
4. **Correlação:** agrupamento explicável, janela temporal, deduplicação, confiança de associação separada de risco, trilha de evidência e corpus rotulado.
5. **Impacto:** grafo com proveniência, qualidade e atualidade de cada relação; cenários hipotéticos; cobertura declarada e incerteza.
6. **Assistente:** RAG limitado ao workspace, referências internas, separação fato/inferência/recomendação, abstenção, defesa contra prompt injection e avaliação automatizada/regressiva.
7. **Operações:** playbooks somente manuais, aprovações, segregação de funções, registro de execução humana e recuperação.
8. **QA transversal:** testes de papéis owner/admin/analyst/viewer, três workspaces reais, falhas de rede, limites, concorrência, restore, carga e pentest independente.

## 5. Critérios de confiança obrigatórios

Cada resultado analítico deve declarar:
- **Evidência:** quais eventos/registros sustentam a conclusão, com identificador, origem e timestamp.
- **Método:** regra, versão, janela e parâmetros utilizados.
- **Estado:** confirmado por regra, candidato, experimental, insuficiente ou bloqueado.
- **Incerteza:** campos ausentes, fontes indisponíveis, baseline em aquecimento ou relações não verificadas.
- **Ação permitida:** informativa, revisão humana ou proposta manual; nunca execução implícita.
- **Limite:** ausência de evento/detecção não equivale a ausência de ameaça.

## 6. Plano de execução e gates

### Gate 0 — integridade da base
- Reconciliar fontes versionadas e Edge Functions implantadas.
- Registrar hashes e contratos de cada função.
- Conferir migrations e estrutura das tabelas sem modificar configurações globais compartilhadas.
- Criar ambiente de teste sem dados de produção.

### Gate 1 — segurança e isolamento
- Testes A/B/C com sessões reais e todos os papéis.
- Negativas de leitura/escrita cruzada, exportação e endpoints.
- Token: emissão, revogação, workspace incorreto, replay, limite e campos retornados.
- Validar cabeçalhos confiáveis no contador público.

### Gate 2 — qualidade analítica
- Corpus controlado e rotulado.
- Métricas de precisão, recall, falsos positivos/negativos e latência.
- Avaliação de baseline, correlação e análise de impacto.
- Testes adversariais do assistente e prova de abstenção.

### Gate 3 — confiabilidade operacional
- Fonte real ponta a ponta.
- Falha de rede, retry/fila, deduplicação e recuperação.
- Backup/restore, RTO/RPO, carga e pentest independente.
- Revisão LGPD, retenção e subprocessadores.

### Gate 4 — homologação limitada
Só liberar as funções que passaram nos gates correspondentes. Publicar fontes efetivamente homologadas, limitações, SLA, retenção e responsabilidades. Não declarar certificação ou proteção autônoma.

## 7. Alterações realizadas nesta rodada

- Ajustes de nomenclatura na interface para não apresentar simulações e baselines experimentais como tecnologias maduras.
- Este relatório foi adicionado como referência de auditoria funcional e capacitação.
- **Não houve redeploy de Edge Functions, alteração de schema, mudança de políticas RLS, ativação de MFA ou mudança de configuração global Supabase.** A divergência entre fonte e função implantada torna inseguro redeployar `swiri-ingest` antes de reconciliar o código.

## 8. Parecer

O SWIRI tem base operacional aproveitável, mas a confiança profissional depende de evidência e avaliação por domínio. O próximo salto de qualidade deve priorizar integridade de fonte, autorização de integrações, isolamento multi-tenant, qualidade de detecção e disciplina de abstenção do assistente — não adicionar mais rótulos de IA.

**Status:** núcleo operacional com capacidades analíticas experimentais e assistidas; homologação comercial condicionada aos gates acima.