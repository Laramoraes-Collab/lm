# Passo a passo — contas e chaves do Prompt Studio AI

Tempo total: cerca de 40 minutos. **Faça pelo computador**: os painéis dessas plataformas funcionam mal no celular.

## Regras de ouro sobre chaves (leia antes)

- Uma chave de API funciona como **senha com cartão de crédito vinculado**. Quem tem a chave gasta o seu crédito.
- **Nunca** cole uma chave no chat, no WhatsApp, em e-mail, na planilha ou num documento.
- Guarde cada chave num **gerenciador de senhas** (Gerenciador de Senhas do Google, Bitwarden ou 1Password).
- A chave só vai para dois lugares:
  1. O **formulário seguro** que eu abro nesta sessão (eu nunca vejo o valor; ele é injetado nas chamadas pelo servidor).
  2. As **variáveis de ambiente da Vercel**, quando o app for publicado.
- Se uma chave vazar, apague-a no painel da plataforma e crie outra. Leva 1 minuto.

---

## Passo 1 — Supabase (banco de dados, login e fotos)

1. Acesse **supabase.com** → **Start your project** → **Continue with GitHub** (use a mesma conta do repositório `Laramoraes-Collab`).
2. Crie uma organização: nome `Lara Moraes`, plano **Free**.
3. **New project**:
   - Name: `prompt-studio-ai`
   - Database Password: clique em **Generate a password** e salve no gerenciador de senhas.
   - Region: **South America (São Paulo)** — dados no Brasil, melhor para LGPD e para velocidade.
   - Clique em **Create new project** e aguarde ~2 minutos.
4. Anote o **Project URL**: menu **Project Settings → Data API** (ou **API**). Tem o formato `https://xxxxxxxx.supabase.co`. A parte `xxxxxxxx` é o *project ref*. Esse endereço não é secreto; você pode me enviar.
5. Crie um **token de acesso** (é o que me permite criar as tabelas e carregar os 3.242 prompts):
   - Clique no seu avatar (canto superior direito) → **Account preferences → Access Tokens** → **Generate new token**.
   - Nome: `claude-setup` · validade: **30 dias**, se a opção existir.
   - Copie e guarde no gerenciador de senhas. **Não me envie pelo chat** — use o formulário seguro (Passo 5).
   - Esse token dá acesso total aos seus projetos Supabase. Depois da configuração inicial, você pode apagá-lo.
6. Login do app: **Authentication → Sign In / Providers → Email**: deixe ativado. Depois que você criar o seu próprio usuário no app, desative **Allow new users to sign up** para que ninguém mais crie conta.

## Passo 2 — OpenAI (imagens, busca inteligente e textos)

> A API é **separada** da assinatura do ChatGPT Plus: tem conta de cobrança própria, paga por uso.

1. Acesse **platform.openai.com** → entre com a mesma conta Google/e-mail do ChatGPT.
2. **Settings → Billing → Add payment details** → cartão de crédito → adicione crédito inicial de **US$ 10**.
   - Desative a **recarga automática** (*auto recharge*) no começo. Assim o gasto nunca passa do crédito que você colocou.
3. **Settings → Limits**: defina um alerta de uso mensal (ex.: US$ 8).
4. **Settings → Organization → General → Verify Organization**: os modelos de imagem (`gpt-image-1`) exigem a verificação da organização (documento + selfie, feita por um parceiro da OpenAI). Pode levar alguns minutos.
5. **API keys → Create new secret key**:
   - Name: `prompt-studio-ai` · Project: Default · Permissions: **All**.
   - Copie na hora (ela só aparece uma vez) e guarde no gerenciador de senhas.

## Passo 3 — Google Gemini (Nano Banana)

1. Acesse **aistudio.google.com** → entre com sua conta Google.
2. Menu **Get API key → Create API key** → escolha **Create API key in new project** (cria um projeto no Google Cloud automaticamente).
3. Copie a chave e guarde no gerenciador de senhas.
4. Ative a cobrança: os modelos de imagem (Nano Banana / Nano Banana Pro) praticamente não têm cota gratuita.
   - Na mesma tela de chaves, clique em **Set up billing** ao lado do projeto → cadastre o cartão no Google Cloud.
5. Crie um teto de gastos: **console.cloud.google.com → Billing → Budgets & alerts → Create budget** → valor de R$ 50/mês, com alertas em 50%, 90% e 100%.

## Passo 4 — Vercel (publicação do app)

1. Acesse **vercel.com → Sign Up → Continue with GitHub** (mesma conta).
2. Plano **Hobby** (gratuito) — serve para uso pessoal e testes.
   - Se for usar o app comercialmente, para clientes pagantes, os termos da Vercel exigem o plano **Pro** (~US$ 20/mês).
3. Por enquanto **não importe o repositório**: eu aviso quando a primeira versão do app estiver pronta. Nesse momento as chaves entram em **Project → Settings → Environment Variables**:

   | Variável | Valor |
   |---|---|
   | `NEXT_PUBLIC_SUPABASE_URL` | Project URL do Passo 1.4 |
   | `NEXT_PUBLIC_SUPABASE_ANON_KEY` | chave *publishable/anon* (Supabase → Project Settings → API Keys) — essa pode ficar pública |
   | `SUPABASE_SERVICE_ROLE_KEY` | chave *secret/service_role* — **secreta** |
   | `OPENAI_API_KEY` | chave do Passo 2.5 — **secreta** |
   | `GEMINI_API_KEY` | chave do Passo 3.3 — **secreta** |

## Passo 5 — Entregar as chaves para esta sessão (sem passar pelo chat)

Quando terminar os passos 1 a 3, me envie apenas:

> "Contas prontas. Project URL: https://xxxxxxxx.supabase.co"

Eu abro um **formulário seguro** para cada chave: token do Supabase, chave OpenAI e chave Gemini. Você cola o valor no formulário, não no chat. Com isso eu consigo:

- criar as tabelas no seu Supabase;
- carregar os 3.242 prompts;
- gerar a busca inteligente (custo < US$ 0,05);
- testar uma geração de imagem real em cada provedor.

## Checklist

- [ ] Supabase: projeto `prompt-studio-ai` em São Paulo, senha do banco guardada
- [ ] Supabase: Project URL anotado + token de acesso guardado
- [ ] OpenAI: crédito de US$ 10, organização verificada, chave guardada
- [ ] Gemini: chave criada, cobrança ativa, orçamento com alerta
- [ ] Vercel: conta criada (sem importar ainda)
