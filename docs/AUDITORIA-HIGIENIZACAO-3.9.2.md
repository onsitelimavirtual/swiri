# SWIRI 3.9.2 — auditoria de código e higienização

Data da revisão: 11/12/2026  
Repositório: `onsitelimavirtual/swiri`  
Branch: `portfoliolimavirtual`

## Escopo inspecionado

- `index.html` (frontend principal e integração Supabase)
- `swiri-3.9.js` (Evidence & Resilience, fila local, correlação, propostas e QA local)
- `swiri-assistant.js` (Assistente somente leitura)
- `README.md`
- `AUDITORIA_TECNICA_E_COMERCIAL.md`
- `tests/swiri-tenant-isolation.mjs`
- `docs/REMEDIACAO-3.9.2-MULTITENANT.md`

A revisão de código não equivale a pentest, revisão integral de migrations/SQL ou auditoria de configuração ao vivo do Supabase.

## Achados

### P0 — teste multi-conta estava limitado a duas contas

O teste anterior exigia somente A e B, embora o requisito operacional tenha passado a ser três contas. A documentação também descrevia duas contas. O teste foi ampliado para três JWTs/subjects distintos, três UUIDs de workspace distintos e leitura cruzada entre todos os pares, em 17 tabelas com escopo de workspace.

**Estado:** correção documental e de teste preparada. Execução real pendente de três sessões autenticadas.

### P1 — README apresentava 3.8.4 como estado corrente

O README dizia que a sincronização pública do frontend 3.8.4 ainda estava pendente, enquanto os arquivos atuais examinados identificam 3.9.2.

**Estado:** README alinhado à versão 3.9.2; as notas 3.8.4 foram mantidas sob histórico.

### P1 — fila local do navegador não é uma fila de ingestão sincronizada

O módulo Evidence & Resilience grava a outbox em `localStorage`, limita a fila a 5.000 itens e informa expressamente que os eventos não são sincronizados. O payload fica no dispositivo e pode persistir entre sessões de navegador.

**Risco operacional:** em dispositivo compartilhado, dados inseridos na fila podem permanecer acessíveis a outro usuário do mesmo perfil de navegador. Não foi alterado o formato nem apagado conteúdo local para evitar perda de dados. Recomenda-se, em uma mudança isolada, particionar a fila por usuário/workspace e oferecer exportação/limpeza explícita na troca de sessão.

### P1 — QA local não homologa isolamento de tenant

O QA local do módulo inclui um item de isolamento multi-conta explicitamente bloqueado. Isso é correto como sinalização, mas não substitui o teste autenticado de três contas.

**Estado:** manter bloqueado até evidência real.

### P2 — identificadores internos legados

O módulo 3.9.2 ainda usa IDs/variáveis como `swiri38-page` e prefixo `s38`. A identificação visual é 3.9.2. Esses identificadores foram preservados porque são usados como seletores e referências internas; renomeá-los sem refatoração coordenada pode quebrar eventos e elementos.

### Segurança observada no frontend

- A chave encontrada no frontend é `sb_publishable`, destinada a uso público do cliente; não foi identificada chave `service_role` nos arquivos examinados.
- Os módulos usam JWT de sessão nas chamadas autenticadas às Edge Functions e consultas de dados.
- O Assistente envia pergunta e contexto limitado à Edge Function; o próprio texto da interface alerta para não enviar segredos ou dados pessoais desnecessários.
- Os dados apresentados por `innerHTML` nos módulos examinados passam por funções de escape para os valores interpolados identificados. Isso reduz risco de injeção, mas não substitui teste dinâmico de XSS.
- A versão da biblioteca Supabase está fixada em `@supabase/supabase-js@2.95.0` via CDN ESM.

## Higienização aplicada nesta revisão

- Alinhamento do README à versão 3.9.2.
- Expansão do teste de isolamento para três contas.
- Inclusão de teste de contrato estático na suíte CI para impedir regressão silenciosa para duas contas; o teste não utiliza credenciais reais nem afirma que o isolamento em produção foi executado.
- Atualização da documentação de homologação para refletir três contas e seus limites.
- Inclusão de `.gitignore` para segredos locais, dependências, logs e artefatos de build/teste.
- Preservação dos identificadores internos legados e do histórico de versões para evitar regressões.

## Pendências não declaradas como concluídas

1. Executar teste de leitura com três usuários e três workspaces reais.
2. Testar INSERT/UPDATE/DELETE com registros descartáveis.
3. Testar RPCs, Edge Functions, Storage e papéis administrativos contra acesso cruzado.
4. Revisar migrations SQL, políticas RLS, funções `SECURITY DEFINER`, grants e proprietários diretamente no Supabase.
5. Testar troca de usuário no mesmo navegador e política de retenção da fila local.
6. Executar varredura de segredos em todo o histórico Git, não apenas nos arquivos atuais.
7. Executar testes dinâmicos de XSS, autorização, carga e recuperação.

## Parecer

A revisão identificou inconsistências de governança do código e cobertura insuficiente do teste multi-conta. As correções desta etapa melhoram a documentação e a cobertura automatizada prevista, mas **não comprovam o isolamento de três contas nem a prontidão comercial**. Nenhum dado de produção, usuário, workspace ou credencial foi alterado.
