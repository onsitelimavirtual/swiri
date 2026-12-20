# Política de Segurança — SWIRI

## Reportar uma vulnerabilidade

Se você encontrou uma vulnerabilidade no SWIRI (console web, APIs, integrações
ou SWIRI Collector), reporte de forma responsável pelo e-mail:

**onsite.limavirtual@gmail.com**

Inclua, se possível:

- descrição do problema e do impacto;
- passos para reproduzir (sem acessar dados de terceiros);
- versão/ambiente afetado e data da observação;
- evidências mínimas necessárias (sem dados pessoais de terceiros).

Não publique detalhes da vulnerabilidade antes de uma correção estar
disponível ou de combinarmos uma divulgação coordenada.

## Escopo

- Console web publicado e código deste repositório.
- Edge Functions e integrações oficiais do SWIRI.
- SWIRI Collector.

Fora de escopo: testes contra contas/workspaces de terceiros, negação de
serviço, engenharia social e spam.

## Compromissos

- Confirmar o recebimento em até **5 dias úteis**.
- Avaliar e classificar o reporte, informando o andamento ao relator.
- Corrigir vulnerabilidades confirmadas conforme a severidade e creditar o
  relator, se ele desejar, após a correção.

Não há programa de recompensa (bug bounty) no momento.

## Boas práticas para usuários

- Use senha forte e exclusiva; ative autenticação multifator quando disponível.
- Trate tokens de integração como senhas: não os compartilhe nem os versione.
- Revogue imediatamente credenciais suspeitas de vazamento.
