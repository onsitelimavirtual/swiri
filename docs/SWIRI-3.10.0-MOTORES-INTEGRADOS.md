# SWIRI 3.10.0 — Motores Integrados e Inteligência Operacional

## Entrega
Camada de apoio integrada, sem substituir o núcleo de ingestão, regras, detecções, incidentes, correlação ou playbooks.

### Componentes
1. **Knowledge Retrieval (Agent Deprom adaptado):** recuperação lexical ponderada sobre coleção local curada de controles de segurança, privacidade, integração e governança. Não é busca semântica nem LLM.
2. **Investigation Desk (EDI adaptado):** contexto de detecções e perguntas de investigação; permite registrar snapshot no Evidence Vault e criar proposta em `swiri_correction_proposals` para revisão humana.
3. **Asset Context (Inventário adaptado):** consulta ativos já existentes no workspace ativo.
4. **Code & Configuration Review (Toolkit adaptado):** análise local por padrões textuais, sem envio do código ao backend.
5. **Evidence Vault (Dataservice adaptado):** reutiliza `swiri_evidence_records` com conteúdo JSON e SHA-256. Esta entrega não implementa upload binário, antivírus, OCR ou armazenamento documental externo.

## Segurança e isolamento
- Leituras filtradas pelo workspace selecionado e sujeitas às políticas RLS existentes.
- O módulo não altera detecções, incidentes, regras, scores ou ações.
- Snapshots e propostas são escritos somente após ação explícita do usuário, com sessão autenticada.
- Propostas permanecem pendentes de revisão; não executam comandos.
- Scanner de código opera no navegador e não transmite o trecho analisado.
- Nenhuma alteração de schema, política RLS, bucket ou configuração global do Supabase nesta versão.

## Limites
- Busca lexical não compreende semântica além dos termos presentes na consulta.
- Scanner heurístico não é SAST, análise AST/dataflow, pentest ou garantia de segurança; pode produzir falsos positivos e falsos negativos.
- Hash comprova correspondência do conteúdo armazenado com o digest, não autenticidade da fonte nem cadeia forense imutável.
- Dados exibidos limitam-se a 100 registros por conjunto e ao que a sessão pode ler.
- Homologação autenticada com perfis e workspaces distintos permanece necessária.

## QA local
Executar:
```bash
node --test tests/swiri-extended-engines.test.mjs
node --check swiri-extended-engines.js
node --check swiri-engine-kernel.js
```


## Ajuste QA
Tokenização remove conectivos frequentes em português para reduzir ruído na recuperação lexical. A suíte de regressão cobre normalização, ordenação, scanner heurístico e limite de entrada.


A interface preserva as identificações históricas **UEBA Lite Adaptativo** e **Digital Twin Graph** para manter a documentação de capacidades preexistentes. O novo módulo não altera esses motores: o grafo permanece uma simulação hipotética e a baseline permanece experimental.
