# SWIRI — Hipóteses de uso, mercado, modelo econômico e sustentabilidade

Data-base: 11/12/2026  
Produto avaliado: SWIRI 3.9.2 / backend `swiri-ingest` v22  
Repositório: `onsitelimavirtual/swiri`

## 1. Resumo executivo

O SWIRI pode ser testado comercialmente como **console de gestão e inteligência operacional assistida para pequenas equipes de TI, prestadores de serviços gerenciados e organizações que precisam organizar eventos, ativos, detecções, incidentes, decisões e evidências**.

O posicionamento não deve ser “antivírus”, EDR, SIEM universal, SOC 24x7, SOAR autônomo ou ferramenta que garante conformidade. O produto não substitui controles de endpoint, firewall, identidade, backup, monitoramento nem equipe de resposta. O valor potencial está em organizar sinais provenientes de ferramentas existentes, contextualizar ativos e registrar triagem e decisões.

**Conclusão comercial:** existe uma hipótese plausível de problema e mercado, mas a disposição de pagar pelo SWIRI ainda não está demonstrada. Não há, nos dados examinados, receita recorrente, clientes pagantes, churn, CAC, margem, custo de suporte, volume real de telemetria ou contratos. Por isso, não é tecnicamente responsável atribuir valuation de empresa ou preço de venda do ativo com precisão.

## 2. O que está demonstrado no produto

Com base na revisão do repositório, das Edge Functions e do esquema Supabase:
- autenticação e workspaces;
- inventário de ativos e relações de dependência cadastradas;
- credenciais de integração com hash, revogação e vínculo a workspace;
- ingestão de eventos com limite por credencial e deduplicação por identificador externo quando fornecido;
- regras determinísticas, detecções e incidentes;
- correlação exploratória por referência de entidade;
- baseline comportamental com critérios mínimos declarados;
- assistente somente leitura, com contexto de workspace;
- propostas/playbooks com execução manual;
- auditoria e relatórios operacionais.

Limites relevantes:
- não foi demonstrada cobertura universal de fontes nem eficácia de detecção em produção;
- score heurístico não é probabilidade calibrada;
- ausência de alerta não prova ausência de ameaça;
- correlação não prova causalidade;
- grafo de dependências não é réplica digital sincronizada;
- playbooks não executam resposta automática;
- homologação multi-organização com três sessões reais, pentest, restore e avaliação de carga permanecem pendentes.

## 3. Melhoria implementada nesta rodada

A Edge Function `swiri-ingest` foi implantada na versão 22. A rota de resultados externos deixou de selecionar e retornar `actor_key`, `feature_vector` e `reasons` das observações comportamentais; retorna apenas `id`, `anomaly_score` e `observed_at`. A resposta declara explicitamente que o acesso é somente leitura e limitado ao workspace, e que não existem escopos por coleção nesta versão.

A fonte implantada foi sincronizada com `supabase/functions/swiri-ingest/index.ts` no repositório. O deploy foi aceito pelo Supabase e a função consta ativa como v22. Não foi possível executar, nesta rodada, uma chamada autenticada de ponta a ponta com credencial de integração nem provar isolamento entre três workspaces. A melhoria reduz exposição de dados, mas não equivale a pentest.

### Evidência de uso observada no banco (consulta agregada em 11/12/2026)

O banco consultado apresentou 4 workspaces, 8 integrações, 193 eventos de telemetria, 1 detecção, 0 incidentes, 172 observações comportamentais e 0 ações registradas. Esses números são fotografia operacional, não quantidade de clientes pagantes. A consulta agregada por tipo/origem mostrou 189 eventos `github.repository.activity` via `generic-webhook`, 1 evento `ti_support.incident`, 1 `ti_support.asset_snapshot` e 1 evento `github.repository.activity` via `swiri-collector` (a soma dos grupos consultados era 192 no momento da consulta; a contagem total subsequente foi 193). A classificação de segurança não estava preenchida no payload de 193 eventos.

**Interpretação:** a telemetria observada é predominantemente atividade de repositório GitHub, e não um corpus de eventos de segurança validado. Uma detecção persistida e nenhum incidente/ação não demonstram eficácia de detecção nem adoção comercial. Antes de vender capacidades de segurança, é necessário conectar fontes representativas e rotular eventos benignos e maliciosos autorizados.

## 4. Hipóteses de uso e clientes prioritários

### Hipótese A — MSPs e consultorias de TI com carteira de pequenas empresas
**Problema:** sinais e incidentes dispersos em ferramentas distintas, pouca padronização de triagem, evidência e prestação de contas.  
**Proposta de valor:** console multi-workspace para organizar ativos, eventos, detecções, incidentes, propostas e relatórios por cliente.  
**Risco:** MSPs podem preferir suas plataformas atuais ou exigir integrações, automação, SLA e suporte 24x7 que o SWIRI ainda não oferece.  
**Teste:** entrevistas com 10 MSPs; 3 pilotos com fontes reais; medir tempo de triagem, horas economizadas, incidentes organizados e disposição de pagar.

### Hipótese B — pequenas e médias organizações sem SOC próprio
**Problema:** falta de processo consistente de inventário, priorização e registro de eventos.  
**Proposta de valor:** visibilidade operacional assistida e trilha de decisão, integrada a controles que a empresa já utiliza.  
**Risco:** orçamento reduzido, baixa maturidade de telemetria e necessidade de serviço humano para operar.  
**Teste:** 5 pilotos com escopo fechado; medir ativação, fontes conectadas, uso semanal, relatórios aceitos e renovação paga.

### Hipótese C — equipes internas de TI/compliance
**Problema:** necessidade de documentar ativos, eventos, incidentes e evidências para gestão e auditoria interna.  
**Proposta de valor:** inventário, fluxo de incidentes, trilha de auditoria e relatórios operacionais.  
**Risco:** exigências de SSO, RBAC detalhado, retenção, exportação, integração com ITSM e controles contratuais.  
**Teste:** 5 entrevistas e 2 pilotos; validar se o comprador é TI, segurança, compliance ou gestão.

### Segmento inicial recomendado para validação

Priorizar MSPs pequenos e consultorias de TI que já operam ferramentas de segurança. O SWIRI pode atuar como camada de coordenação, não como substituto dos produtos de proteção. Esse segmento permite testar múltiplos workspaces e recorrência por carteira, mas a escolha permanece uma hipótese até obter pilotos pagos.

## 5. Mercado e concorrência — evidência externa

A Brasscom publicou em 07/10/2026 uma projeção de gastos brasileiros em cibersegurança de R$ 25,6 bilhões em 2026 e R$ 38,2 bilhões em 2029, crescimento projetado de 49% no período. É contexto de mercado, não tamanho do mercado endereçável pelo SWIRI e não previsão de vendas da Lima Virtual. Fonte: https://brasscom.org.br/mercado-brasileiro-de-ciberseguranca-deve-movimentar-r-127-bi-ate-2029-aponta-estudo-da-brasscom/

Referências de preços públicos para produtos adjacentes:
- Microsoft Defender para Empresas: página brasileira informa R$ 13,70 por usuário/mês em cobrança anual; inclui capacidades de proteção de endpoint. Não é comparável diretamente ao SWIRI, que não é EDR. https://www.microsoft.com/pt-br/security/small-medium-business/pricing
- CrowdStrike Falcon Go: página em português apresenta US$ 7,99 por dispositivo/mês em cobrança mensal e US$ 59,99 por dispositivo/ano; é produto de endpoint. Também não é comparável diretamente. https://www.crowdstrike.com/pt-br/pricing/falcon-go/

Esses preços mostram que clientes já podem comprar ferramentas de proteção por usuário/dispositivo. O SWIRI precisará justificar uma camada adicional de valor — integração, organização operacional, evidências e relatórios — sem competir apenas por preço com EDRs ou ferramentas gratuitas.

O NIST CSF 2.0 organiza resultados de segurança em seis funções contínuas: Govern, Identify, Protect, Detect, Respond e Recover. O SWIRI pode mapear controles e evidências para apoiar gestão, mas não deve declarar conformidade ou certificação automática. Fonte: https://www.nist.gov/publications/nist-cybersecurity-framework-csf-20

A ANPD mantém guia e checklist de segurança para agentes de tratamento de pequeno porte. Isso oferece uma referência de necessidades e controles administrativos/técnicos, mas o SWIRI não deve ser anunciado como solução de adequação à LGPD. Fontes: https://www.gov.br/anpd/pt-br/centrais-de-conteudo/materiais-educativos-e-publicacoes/guia-orientativo-sobre-seguranca-da-informacao-para-agentes-de-tratamento-de-pequeno-porte e https://www.gov.br/anpd/pt-br/centrais-de-conteudo/checklist-vf.pdf

## 6. Modelo comercial a testar

### Oferta inicial
**SWIRI Gestão Operacional**
- gestão de workspaces e ativos;
- ingestão de fontes explicitamente homologadas;
- regras determinísticas e triagem;
- gestão de incidentes e decisões;
- relatórios e trilha de auditoria;
- recomendações assistidas e playbooks manuais.

### Estrutura de monetização a validar (hipóteses, não preços aprovados)
| Plano experimental | Cliente | Faixa mensal a testar | Limites a definir |
|---|---|---:|---|
| Essencial | pequena equipe interna | R$ 149–299 | 1 workspace, limite de ativos/eventos, suporte em horário comercial |
| Profissional | MSP/consultoria pequena | R$ 399–899 | múltiplos workspaces, limites por cliente, relatórios |
| Parceiro | MSP com maior carteira | R$ 1.200–2.500 | maior volume, onboarding, suporte e limites negociados |

As faixas são hipóteses para entrevistas e testes de preço. Não são preços de mercado comprovados nem devem ser publicados antes de medir custos, impostos, suporte e aceitação. Implantação, integração customizada e serviço gerenciado devem ser cobrados separadamente, com escopo e SLA explícitos.

### Receita recorrente e serviços
- assinatura SaaS por workspace/volume;
- taxa de onboarding e integração;
- serviços profissionais de configuração, inventário e treinamento;
- serviço gerenciado opcional somente após capacidade operacional, escala, cobertura e SLA demonstrados.

Evitar prometer monitoramento 24x7 ou resposta a incidentes até existir equipe, escala de plantão, procedimentos, seguro/contratos e infraestrutura correspondentes.

## 7. Unit economics e sustentabilidade financeira

Não existem dados reais suficientes para calcular margem ou valuation. Usar o seguinte modelo e preencher com dados dos pilotos:

- MRR = clientes ativos × receita média mensal por cliente.
- Receita bruta mensal = MRR + serviços pontuais.
- Margem bruta = (receita − infraestrutura variável − APIs/modelos − suporte direto − custos de terceiros) ÷ receita.
- CAC = despesas comerciais e marketing ÷ novos clientes pagantes.
- Payback CAC = CAC ÷ margem bruta mensal média por cliente.
- Churn de clientes = clientes perdidos no período ÷ clientes no início do período.
- LTV simplificado = margem bruta mensal média por cliente ÷ churn mensal, somente quando churn tiver amostra estável e período representativo.
- Ponto de equilíbrio = custos fixos mensais ÷ contribuição mensal média por cliente.

Custos que precisam ser medidos:
1. Supabase: banco, egress, compute, storage, backups e logs.
2. IA: tokens/modelos, limites, fallback e custo por consulta.
3. Observabilidade: logs, métricas, alertas e retenção.
4. Integrações: manutenção de conectores, mudanças de API e suporte.
5. Operação: onboarding, suporte, QA, incidentes, atualizações e segurança.
6. Comercial/administrativo: impostos, meios de pagamento, contratos, contabilidade e aquisição de clientes.

**Regra de sustentabilidade:** não oferecer plano ilimitado. Definir limites de eventos/mês, retenção, ativos, workspaces, chamadas de IA, armazenamento e suporte. Alertar o cliente antes de exceder franquias. Medir custo variável por cliente e por 1.000 eventos.

## 8. Valor de mercado: o que pode e o que não pode ser afirmado

Há três conceitos diferentes:
1. **Mercado endereçável:** gastos gerais com cibersegurança no Brasil; os números Brasscom não são TAM/SAM/SOM específico do SWIRI.
2. **Preço do produto:** deve resultar de pilotos pagos, comparação de alternativas, custo de servir e valor percebido.
3. **Valuation da empresa/produto:** exige receita recorrente, crescimento, churn, margem, CAC, contratos, propriedade intelectual, risco técnico e dependência dos fundadores.

Com a evidência atual, não há base para valuation numérico responsável. O valor econômico comprovável hoje é o de um ativo de software em desenvolvimento com código, arquitetura, documentação e funções implantadas, mas com validação comercial e operacional incompleta. Uma avaliação patrimonial independente pode estimar custo de reposição, mas isso não equivale ao preço que compradores pagarão.

## 9. Sustentabilidade do negócio e impactos

### Econômica
- receita recorrente com limites de consumo;
- onboarding cobrado;
- serviço profissional com margem e escopo;
- diversificação de provedores e controle de custos de IA;
- caixa reservado para segurança, suporte e manutenção.

### Operacional
- evitar dependência de uma única pessoa para suporte e deploy;
- runbooks, documentação, testes automatizados e gestão de incidentes;
- backups testados e plano de continuidade;
- política de versões, changelog e compatibilidade;
- fornecedores e subprocessadores inventariados.

### Ambiental e social
- dimensionar retenção e telemetria para não armazenar dados sem finalidade;
- reduzir duplicidade de eventos e armazenamento desnecessário;
- usar recursos de computação de forma proporcional à carga;
- capacitar equipes de TI e MSPs;
- facilitar acesso a processos básicos de segurança sem alegar substituição de especialistas.

ODS potencialmente relacionados: ODS 8 (trabalho decente e crescimento econômico), ODS 9 (indústria, inovação e infraestrutura) e ODS 12 (consumo e produção responsáveis). A relação é uma oportunidade de desenho e mensuração de impacto, não certificação nem comprovação de contribuição já realizada.

## 10. Plano de validação em 90 dias

### Dias 1–30 — problema e comprador
- entrevistar 10 MSPs e 5 organizações finais;
- documentar problema atual, ferramentas usadas, custo/hora, frequência de incidentes e comprador;
- demonstrar protótipo com dados sintéticos claramente identificados;
- obter 3 cartas de intenção ou compromissos de piloto, sem contabilizá-los como receita.

### Dias 31–60 — pilotos com dados reais autorizados
- iniciar 3 pilotos limitados;
- homologar pelo menos uma fonte real por piloto;
- medir eventos aceitos/rejeitados, latência, duplicatas, cobertura, falsos positivos, horas de suporte e custo variável;
- executar testes de isolamento multi-tenant e restauração;
- registrar falhas e suspender alegações que não passarem.

### Dias 61–90 — disposição de pagar e repetibilidade
- converter ao menos 2 pilotos em contratos pagos ou registrar claramente as razões da recusa;
- testar duas faixas de preço;
- medir ativação, uso semanal, retenção, margem bruta preliminar e custo de onboarding;
- decidir entre SaaS, licenciamento para MSP, serviço gerenciado ou encerramento/reformulação da hipótese.

## 11. Critérios de decisão comercial

Não escalar vendas antes de:
- três workspaces/organizações testados com sessões reais e negativos cruzados;
- fonte de telemetria real homologada ponta a ponta;
- contratos e política de tratamento/retention revisados;
- backups e restauração demonstrados;
- pentest independente e correção de achados críticos;
- custo por cliente medido;
- pelo menos dois clientes pagantes com uso recorrente e feedback documentado.

## 12. Parecer final

**Hipótese de negócio:** plausível, ainda não validada.  
**Melhor posicionamento inicial para testar:** camada operacional para MSPs/consultorias e equipes de TI que já possuem ferramentas de segurança.  
**Modelo a testar:** SaaS com limites por workspace/volume, onboarding pago e serviços profissionais opcionais.  
**Valor de mercado/valuation:** não quantificável com rigor sem receita, clientes, churn, margem e custo de servir.  
**Sustentabilidade:** depende de limites de consumo, baixo custo de suporte, integração repetível, retenção, governança de dados e não prometer SOC/EDR/SOAR autônomo.

O SWIRI deve vender organização operacional, rastreabilidade e apoio à decisão — não prometer que detecta tudo, impede ataques ou substitui uma equipe de segurança.

## Fontes externas consultadas
1. Brasscom, Relatório de Cibersegurança 2026, 07/10/2026: https://brasscom.org.br/mercado-brasileiro-de-ciberseguranca-deve-movimentar-r-127-bi-ate-2029-aponta-estudo-da-brasscom/
2. Microsoft, preços de segurança para pequenas e médias empresas: https://www.microsoft.com/pt-br/security/small-medium-business/pricing
3. CrowdStrike, Falcon Go: https://www.crowdstrike.com/pt-br/pricing/falcon-go/
4. NIST, Cybersecurity Framework 2.0: https://www.nist.gov/publications/nist-cybersecurity-framework-csf-20
5. ANPD, Guia de Segurança da Informação para agentes de pequeno porte: https://www.gov.br/anpd/pt-br/centrais-de-conteudo/materiais-educativos-e-publicacoes/guia-orientativo-sobre-seguranca-da-informacao-para-agentes-de-tratamento-de-pequeno-porte
6. ANPD, Checklist de medidas de segurança: https://www.gov.br/anpd/pt-br/centrais-de-conteudo/checklist-vf.pdf
