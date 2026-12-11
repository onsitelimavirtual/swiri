# SWIRI 3.8.4 — Auditoria de inconsistência visual e validação

## Evidência recebida
A captura mostra o console conectado ao backend e o título `SWIRI Intelligence Assistant 3.8.3`.
A resposta do Assistente foi concluída em 17.441 ms e apresentou um resumo de fontes autorizadas: `swiri_incidents` (0), `swiri_evidence_records` (0), um perfil comportamental/UEBA e quatro integrações (uma ativa e três pendentes).
Isso comprova uma execução bem-sucedida observada na sessão capturada, não comprova eficácia de detecção nem ausência de incidentes.

## Causa provável
No pacote-fonte 3.8.4, `index.html` e `swiri-assistant.js` já identificam a versão 3.8.4. Porém, a referência original do módulo era estática (`./swiri-assistant.js`), sem identificador de versão. Publicação parcial ou cache do GitHub Pages/CDN/navegador pode manter a cópia antiga do módulo, exibindo 3.8.3. A captura isolada não distingue cache de publicação parcial.

## Correções incluídas
1. Referência do módulo com cache-buster `?v=3.8.4-r1`.
2. Quebra de palavras e limite de largura nas respostas longas, reduzindo corte horizontal em telas móveis.
3. Mantida a versão do produto 3.8.4; não foi criada versão 3.8.5 apenas para corrigir cache/identificação.

## Validação executada
- Node.js `node --test`: 36 testes aprovados, 0 falhas.
- Python `python -m unittest discover -s tests -p 'test_*.py'`: 50 testes aprovados, 0 falhas.
- Verificação estática: título do Assistente e console no pacote são 3.8.4; referência de módulo contém cache-buster `3.8.4-r1`.

## Limites
- Testes locais não publicam GitHub Pages.
- Nenhum deploy do frontend foi executado nesta revisão.
- A captura não substitui teste HTTP com duas contas reais, pentest, carga, backup/restauração e homologação operacional.

## Orientação de publicação
Publicar em conjunto `index.html` e `swiri-assistant.js` do pacote 3.8.4 na branch efetivamente vinculada ao GitHub Pages. Após o deploy, abrir em janela anônima ou limpar os dados do site e confirmar o título 3.8.4. Se continuar em 3.8.3, verificar se o domínio Pages aponta para a branch/repositório esperado e se o deploy publicou os arquivos corretos.
