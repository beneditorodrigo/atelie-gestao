create extension if not exists pgcrypto with schema extensions;

-- Funcionarios passam a ser os usuarios do sistema
alter table public.employees
  add column email text,
  add column role text not null default 'staff' check (role in ('super','staff')),
  add column has_access boolean not null default false;
create unique index employees_email_key on public.employees (lower(email)) where email is not null;

-- Senhas ficam em tabela propria, sem acesso pela API (somente funcoes abaixo)
create table public.employee_credentials (
  employee_id uuid primary key references public.employees(id) on delete cascade,
  password_hash text not null,
  failed_attempts integer not null default 0,
  locked_until timestamptz,
  updated_at timestamptz not null default now()
);
create table public.app_sessions (
  token_hash text primary key,
  employee_id uuid not null references public.employees(id) on delete cascade,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null
);
create index app_sessions_employee_idx on public.app_sessions (employee_id);
alter table public.employee_credentials enable row level security;
alter table public.app_sessions enable row level security;
revoke all on public.employee_credentials, public.app_sessions from anon, authenticated;

-- Super usuario (a senha e definida a parte, nunca neste arquivo: veja o README)
insert into public.employees (name, phone, email, role)
values ('Benedito Rodrigo', '89 999218433', 'rodrigodacunha7@gmail.com', 'super')
on conflict do nothing;

-- Sessao: o app envia o token no cabecalho x-session-token
create or replace function public._session_hash() returns text
language sql stable security definer set search_path = ''
as $$
  select encode(extensions.digest(coalesce(nullif(current_setting('request.headers', true), '')::json ->> 'x-session-token', ''), 'sha256'), 'hex')
$$;

create or replace function public.current_employee_id() returns uuid
language sql stable security definer set search_path = ''
as $$
  select s.employee_id from public.app_sessions s
  where s.token_hash = public._session_hash() and s.expires_at > now()
  limit 1
$$;

create or replace function public.is_super() returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (select 1 from public.employees e where e.id = public.current_employee_id() and e.role = 'super')
$$;

create or replace function public.app_login(p_email text, p_password text)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  e public.employees;
  c public.employee_credentials;
  tok text;
begin
  select * into e from public.employees where lower(email) = lower(trim(coalesce(p_email, '')));
  if not found then
    perform extensions.crypt(coalesce(p_password, ''), extensions.gen_salt('bf', 10));
    return jsonb_build_object('ok', false, 'error', 'E-mail ou senha incorretos.');
  end if;
  select * into c from public.employee_credentials where employee_id = e.id;
  if not found then
    return jsonb_build_object('ok', false, 'error', 'Seu acesso ainda não foi liberado. Peça ao administrador para criar a sua senha.');
  end if;
  if c.locked_until is not null and c.locked_until > now() then
    return jsonb_build_object('ok', false, 'error', 'Muitas tentativas incorretas. Tente de novo em alguns minutos.');
  end if;
  if c.password_hash <> extensions.crypt(coalesce(p_password, ''), c.password_hash) then
    update public.employee_credentials set
      failed_attempts = case when failed_attempts + 1 >= 5 then 0 else failed_attempts + 1 end,
      locked_until = case when failed_attempts + 1 >= 5 then now() + interval '15 minutes' else locked_until end
    where employee_id = e.id;
    return jsonb_build_object('ok', false, 'error', 'E-mail ou senha incorretos.');
  end if;
  update public.employee_credentials set failed_attempts = 0, locked_until = null where employee_id = e.id;
  delete from public.app_sessions where expires_at < now();
  tok := encode(extensions.gen_random_bytes(32), 'hex');
  insert into public.app_sessions (token_hash, employee_id, expires_at)
    values (encode(extensions.digest(tok, 'sha256'), 'hex'), e.id, now() + interval '30 days');
  return jsonb_build_object('ok', true, 'token', tok,
    'user', jsonb_build_object('id', e.id, 'name', e.name, 'phone', e.phone, 'email', e.email, 'role', e.role));
end $$;

create or replace function public.app_me() returns jsonb
language sql stable security definer set search_path = ''
as $$
  select jsonb_build_object('id', e.id, 'name', e.name, 'phone', e.phone, 'email', e.email, 'role', e.role)
  from public.employees e where e.id = public.current_employee_id()
$$;

create or replace function public.app_logout() returns jsonb
language plpgsql security definer set search_path = ''
as $$
begin
  delete from public.app_sessions where token_hash = public._session_hash();
  return jsonb_build_object('ok', true);
end $$;

-- Somente o super usuario define ou troca senhas
create or replace function public.set_employee_password(p_employee_id uuid, p_password text)
returns jsonb language plpgsql security definer set search_path = ''
as $$
begin
  if not public.is_super() then
    raise exception 'Apenas o administrador pode definir senhas.' using errcode = '42501';
  end if;
  if length(coalesce(p_password, '')) < 8 then
    raise exception 'A senha precisa ter pelo menos 8 caracteres.' using errcode = '22023';
  end if;
  if not exists (select 1 from public.employees where id = p_employee_id) then
    raise exception 'Funcionário não encontrado.' using errcode = 'P0002';
  end if;
  if not exists (select 1 from public.employees where id = p_employee_id and email is not null) then
    raise exception 'Cadastre o e-mail do funcionário antes de criar a senha.' using errcode = '22023';
  end if;
  insert into public.employee_credentials (employee_id, password_hash)
    values (p_employee_id, extensions.crypt(p_password, extensions.gen_salt('bf', 10)))
  on conflict (employee_id) do update
    set password_hash = excluded.password_hash, failed_attempts = 0, locked_until = null, updated_at = now();
  update public.employees set has_access = true where id = p_employee_id;
  delete from public.app_sessions where employee_id = p_employee_id and token_hash <> public._session_hash();
  return jsonb_build_object('ok', true);
end $$;

revoke all on function public._session_hash() from public, anon, authenticated;
revoke all on function public.current_employee_id(), public.is_super(), public.app_login(text, text), public.app_me(), public.app_logout(), public.set_employee_password(uuid, text) from public, anon, authenticated;
grant execute on function public.current_employee_id(), public.is_super(), public.app_login(text, text), public.app_me(), public.app_logout(), public.set_employee_password(uuid, text) to anon, authenticated;
