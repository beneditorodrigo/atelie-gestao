# Vanessa Personalizados

Gestão do ateliê: encomendas com checklist de etapas, estoque, clientes e funcionários, com login.
Site estático (um `index.html`) que fala direto com o Supabase.

## Estrutura

- `index.html`: o app inteiro (HTML, CSS e JS).
- `assets/logo.jpg`: logo da Vanessa, usado no topo, na tela de login e como ícone da aba.
- `supabase/migrations/`: SQL do banco, em ordem de data. Serve para recriar o banco em outro projeto.

## Login e permissões

- Entra com e-mail e senha. Sem login, o banco não devolve nenhum dado.
- Funcionários e usuários são a mesma lista (aba Funcionários): nome, telefone, e-mail e senha.
- **Só o administrador (super usuário) cria ou troca senhas.** Funcionário comum cadastra outro funcionário, mas sem senha, e quem não tem senha não consegue entrar.
- Funcionário comum edita a si mesmo e quem ainda não tem acesso. Só o administrador exclui funcionários.
- As regras valem no banco (funções e RLS), não só na tela.
- Cada conta trava por 15 minutos depois de 5 senhas erradas.
- A sessão dura 30 dias e é guardada no navegador. Ao sair, ela é encerrada no banco.

### Primeira senha do administrador

A migração cria o administrador sem senha. A senha nunca fica no repositório. Defina no SQL Editor do Supabase:

```sql
insert into public.employee_credentials (employee_id, password_hash)
select id, extensions.crypt('<SENHA>', extensions.gen_salt('bf', 10))
from public.employees where lower(email) = 'rodrigodacunha7@gmail.com'
on conflict (employee_id) do update set password_hash = excluded.password_hash, failed_attempts = 0, locked_until = null;
update public.employees set has_access = true where lower(email) = 'rodrigodacunha7@gmail.com';
```

Depois disso, o administrador troca a própria senha e cria as dos funcionários pelo app (aba Funcionários).

## Banco (Supabase, projeto `atelie-gestao`)

Dados: `orders`, `order_steps`, `order_items`, `steps` (catálogo de etapas com funcionário responsável), `customers`, `employees`, `inventory_items`, `categories`, `units`.
Acesso: `employee_credentials` (hash bcrypt das senhas) e `app_sessions` (sessões). Nenhuma das duas é acessível pela API.
Funções: `app_login`, `app_me`, `app_logout`, `set_employee_password`.

O app usa a chave pública `anon` (JWT legado) e envia o token da sessão no cabeçalho `x-session-token`.
As políticas RLS só liberam as linhas quando esse token é válido.

## Configuração

No começo do `<script>` do `index.html`: `SUPABASE_URL` e `SUPABASE_KEY` (chave `anon`).

## Publicar

O site não tem build. Qualquer hospedagem estática serve.

- **Netlify:** Add new site → Import from Git → escolha este repositório. Build command vazio e publish directory `/`.
- **Vercel:** Import Project → framework "Other", sem build command.

Depois disso, cada alteração enviada para a branch `main` publica sozinha.
