# SWIRI 3.9.0 — publicação e ativação

## GitHub Pages
1. Publique o conteúdo desta pasta na raiz da branch configurada no GitHub Pages.
2. Confirme que `index.html`, `swiri-3.8.js` e `swiri-assistant.js` estão na raiz.
3. O módulo do Assistente usa `swiri-assistant.js?v=3.9.0-r1` para evitar cache da interface anterior.

## GitHub Actions
No repositório de origem, configure:
- Actions Variable `SWIRI_INGEST_URL`: URL HTTPS completa da função `/functions/v1/swiri-ingest/event`.
- Actions Secret `SWIRI_INGEST_TOKEN`: token da integração SWIRI (não commitar).
- Permissões do workflow `security-events: read` (já declaradas no arquivo).

O workflow consulta alertas abertos de Secret Scanning, Code Scanning e Dependabot. Ele transmite apenas número do alerta, severidade/classificação e data de atualização. Não transmite valor de segredo, conteúdo de código, snippet, caminho de arquivo ou diff.

## Verificação pós-publicação
1. Execute `SWIRI GitHub Telemetry` em Actions.
2. Confirme se o workflow terminou com sucesso.
3. No SWIRI, execute `QA Evidence-Driven 3.9.0`.
4. Verifique os diagnósticos por regra. Sem alertas reais abertos, não haverá detecção positiva e o bloqueio deve permanecer.
5. Não altere regras para corresponder a `push` ou `workflow_dispatch`.

## Supabase
Esta versão não exige nova migração SQL. Mantém as funções e políticas da linha 3.8.4. Se o código Supabase da 3.8.4 ainda não estiver implantado no projeto de destino, faça essa implantação separadamente e valide o projeto/ambiente antes.

## Critério comercial
A versão permanece Release Candidate. A publicação não equivale à homologação comercial. Continuam necessários testes com duas sessões reais, pentest, carga, backup/restauração e validação das fontes adicionais.


## 3.9.0 — mudança adicional
O workflow normaliza severidades do Code Scanning e Dependabot para o enum SWIRI e registra `alert_class`/`alert_state`. Após publicar, executar Actions e confirmar os payloads aceitos no workspace correto.
