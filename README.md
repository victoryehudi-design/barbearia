# Sistema de agendamento para barbearia

Sistema web responsivo para agendamento de serviços, com área do cliente e painel do profissional.

## Estrutura
- `index.html`: interface do cliente e painel profissional.
- `supabase/schema.sql`: tabelas, políticas RLS e funções SQL.
- `netlify/functions/`: funções de backend para reservas, consulta e pagamentos.
- `netlify.toml`: configuração de publicação e funções Netlify.

## Configuração
1. Crie um projeto no https://supabase.com.
2. Execute `supabase/schema.sql` no SQL Editor.
3. Copie a URL do projeto e a chave pública (anon/publishable) para a configuração no início do `index.html`.
4. Crie o usuário profissional em Supabase Authentication com uma senha forte.
5. Configure no Netlify as variáveis `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `MERCADOPAGO_ACCESS_TOKEN`, `MERCADOPAGO_WEBHOOK_SECRET` e `SITE_URL`.
6. Conecte este repositório ao Netlify. Publish directory: `.`; build command: `echo static-site-ready`.

## Segurança
- Nunca coloque a chave `service_role`, tokens de pagamento ou segredos no HTML ou no GitHub.
- Não use senha fixa ou fraca no painel profissional.
- Use credenciais de teste e faça homologação antes de pagamentos reais.
- A integração de pagamento precisa de revisão adicional, incluindo validação de assinatura do webhook e rotina para expirar reservas não pagas.

## Desenvolvimento local
Instale Node.js e Netlify CLI, rode `npm install` e depois `npm run dev`. Guarde as variáveis em `.env`, que não deve ser enviado ao Git.


## Atualização de segurança e deploy

- O frontend usa apenas `SUPABASE_URL` e `SUPABASE_PUBLISHABLE_KEY`. A chave `SUPABASE_SECRET_KEY` fica exclusivamente nas variáveis de ambiente das Netlify Functions.
- Cadastre `SUPABASE_JWKS_URL` no formato `https://SEU_PROJECT_REF.supabase.co/auth/v1/.well-known/jwks.json`.
- Instale as dependências com `npm install`; a dependência `@supabase/server` valida o JWT na função `staff-auth`.
- No Supabase, atribua `app_metadata.role = barber_admin` ao usuário autorizado por meio de ferramenta administrativa segura. Não use `user_metadata` para permissões. Faça logout/login para renovar o token.
- Execute a migração `supabase/migrations/202612020001_staff_role_rls.sql` no SQL Editor depois de revisar as políticas existentes e fazer backup.
- Configure no Netlify: `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, `SUPABASE_SECRET_KEY`, `SUPABASE_JWKS_URL`, `MERCADOPAGO_ACCESS_TOKEN`, `MERCADOPAGO_WEBHOOK_SECRET` e `SITE_URL`. Nunca salve valores secretos no GitHub.
- O webhook verifica a assinatura `x-signature` e confirma o pagamento consultando a API do Mercado Pago. Teste com credenciais de teste antes de produção.
- Pagamentos e credenciais devem ser configurados e administrados por um adulto responsável. Não use credenciais reais em repositórios ou mensagens.
