# Ateliê Vanessa

Gestão do ateliê: encomendas com checklist de etapas, estoque, clientes e funcionários.
Site estático (um `index.html`) que fala direto com o Supabase.

## Estrutura

- `index.html`: o app inteiro (HTML, CSS e JS).
- `assets/logo.jpg`: logo da Vanessa, usado no cabeçalho e como ícone da aba.
- `supabase/migrations/`: SQL do banco, em ordem de data. Serve para recriar o banco em outro projeto.

## Banco (Supabase, projeto `atelie-gestao`)

Tabelas: `orders`, `order_steps`, `order_items`, `steps` (catálogo de etapas com funcionário responsável), `customers`, `employees`, `inventory_items`, `categories`, `units`.

As políticas RLS liberam leitura e escrita para a chave pública, porque o ateliê não usa login.
Quem tiver o link do site consegue ver e alterar os dados.

## Configuração

No começo do `<script>` do `index.html`:

- `SUPABASE_URL`
- `SUPABASE_KEY` (chave publicável, `sb_publishable_...`)

## Publicar

O site não tem build. Qualquer hospedagem estática serve.

- **Netlify:** Add new site → Import from Git → escolha este repositório. Build command vazio e publish directory `/`.
- **Vercel:** Import Project → framework "Other", sem build command.

Depois disso, cada alteração enviada para a branch `main` publica sozinha.
