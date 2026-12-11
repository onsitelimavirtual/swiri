# SWIRI 3.8.5 — Detection Reliability & Commercial Readiness

## Objetivo
Corrigir a integração de telemetria GitHub para que eventos de atividade rotineira não sejam confundidos com evidências de alertas de segurança.

## Implementação
- Consulta autenticada read-only das APIs de alertas abertos do GitHub: Secret Scanning, Code Scanning e Dependabot.
- Normalização para `secret_scanning_alert`, `code_scanning_alert` e `repository_vulnerability_alert`, correspondentes às regras já existentes.
- Encaminhamento apenas de metadados mínimos: número, severidade, data de atualização e identificador do repositório.
- Nunca solicitar ou transmitir valor de segredo, snippet, diff, patch ou conteúdo de código.
- Chave idempotente baseada em repositório, classe de alerta, número e `updated_at`.
- Evento `repository.publicized` normalizado para `public`; evento `delete` encaminhado para regra de remoção de branch.
- Consulta agendada a cada seis horas, além de eventos manuais e de repositório.

## Limites explícitos
- A API retorna alertas abertos existentes; não oferece cobertura histórica completa nem evento em tempo real.
- Sem alertas abertos, não é criada evidência artificial.
- Regras de identidade, endpoint/ransomware, nuvem, prompt injection e cadeia de suprimentos continuam sem amostra até conectar fontes apropriadas.
- Digital Twin não recebe relações inventadas.
- QA deve continuar `blocked` enquanto verificações dependentes de evidência real não forem satisfeitas.

## Configuração necessária no GitHub
- `SWIRI_INGEST_URL` em Actions Variables.
- `SWIRI_INGEST_TOKEN` em Actions Secrets.
- Permissões do workflow: `security-events: read`, além de `contents`, `issues` e `pull-requests` em leitura.
- O token SWIRI permanece em secret; nunca colocar no repositório.

## Validação
Testes locais verificam contrato do workflow, mapeamento dos três tipos de alerta, permissão read-only, normalização de eventos e política de não fabricar evidências. Eles não comprovam que o GitHub tenha alertas abertos nem substituem execução real do workflow.
