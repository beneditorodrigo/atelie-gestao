-- Novas tabelas
create table public.customers (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  phone text,
  created_at timestamptz not null default now()
);
create unique index customers_name_key on public.customers (lower(name));

create table public.employees (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  phone text,
  created_at timestamptz not null default now()
);
create unique index employees_name_key on public.employees (lower(name));

create table public.categories (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  created_at timestamptz not null default now()
);
create unique index categories_name_key on public.categories (lower(name));

create table public.units (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  created_at timestamptz not null default now()
);
create unique index units_name_key on public.units (lower(name));

-- Catalogo de etapas: nome + funcionario responsavel
create table public.steps (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  employee_id uuid references public.employees(id) on delete set null,
  created_at timestamptz not null default now()
);
create index steps_employee_idx on public.steps (employee_id);

insert into public.categories (name) values ('Balões'),('Vinil / adesivo'),('Fitas e confetes'),('Estrutura / kits'),('Outros');
insert into public.units (name) values ('un'),('pct'),('m'),('rolo'),('kit'),('cm');
insert into public.steps (name) values ('Confirmar pedido e detalhes'),('Separar materiais'),('Produzir / montar'),('Conferir e embalar'),('Entregar');

-- Estoque: categoria e unidade viram referencias
alter table public.inventory_items
  add column category_id uuid references public.categories(id) on delete restrict,
  add column unit_id uuid references public.units(id) on delete restrict;

insert into public.units (name)
  select distinct on (lower(unit)) unit from public.inventory_items i
  where not exists (select 1 from public.units u where lower(u.name) = lower(i.unit));

update public.inventory_items i set category_id = c.id
  from public.categories c
  where c.name = case i.category
    when 'baloes' then 'Balões' when 'vinil_adesivo' then 'Vinil / adesivo'
    when 'fitas_confetes' then 'Fitas e confetes' when 'estrutura_kits' then 'Estrutura / kits'
    else 'Outros' end;
update public.inventory_items i set unit_id = u.id from public.units u where lower(u.name) = lower(i.unit);

alter table public.inventory_items
  alter column category_id set not null,
  alter column unit_id set not null;
alter table public.inventory_items drop column category, drop column unit;
create index inventory_items_category_idx on public.inventory_items (category_id);
create index inventory_items_unit_idx on public.inventory_items (unit_id);

-- Encomendas: tema + cliente unico
alter table public.orders rename column title to theme;
alter table public.orders add column customer_id uuid references public.customers(id) on delete restrict;

insert into public.customers (name)
  select distinct trim(c) from public.orders, unnest(clients) c where trim(c) <> ''
  on conflict do nothing;
update public.orders o set customer_id = (
    select id from public.customers where lower(name) = lower(trim(o.clients[1])))
  where coalesce(array_length(o.clients, 1), 0) > 0;
update public.orders set notes = concat_ws(E'\n', notes,
    'Demais clientes: ' || array_to_string(clients[2:array_length(clients, 1)], ', '))
  where coalesce(array_length(clients, 1), 0) > 1;
alter table public.orders drop column clients, drop column description;
create index orders_customer_idx on public.orders (customer_id);

-- Etapas da encomenda: referencia o catalogo
insert into public.steps (name)
  select distinct on (lower(label)) label from public.order_steps os
  where not exists (select 1 from public.steps s where lower(s.name) = lower(os.label));
alter table public.order_steps add column step_id uuid references public.steps(id) on delete cascade;
update public.order_steps os set step_id = (
    select s.id from public.steps s where lower(s.name) = lower(os.label) order by s.created_at limit 1);
alter table public.order_steps alter column step_id set not null;
alter table public.order_steps drop column label;
create index order_steps_step_idx on public.order_steps (step_id);

-- Itens da encomenda (vindos do estoque)
create table public.order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  item_id uuid not null references public.inventory_items(id) on delete cascade,
  quantity numeric(12,2) not null default 1 check (quantity > 0),
  created_at timestamptz not null default now(),
  unique (order_id, item_id)
);
create index order_items_item_idx on public.order_items (item_id);

-- RLS (uso interno sem login, igual as demais tabelas)
alter table public.customers enable row level security;
alter table public.employees enable row level security;
alter table public.categories enable row level security;
alter table public.units enable row level security;
alter table public.steps enable row level security;
alter table public.order_items enable row level security;
create policy "atelie_customers_all" on public.customers for all to anon, authenticated using (true) with check (true);
create policy "atelie_employees_all" on public.employees for all to anon, authenticated using (true) with check (true);
create policy "atelie_categories_all" on public.categories for all to anon, authenticated using (true) with check (true);
create policy "atelie_units_all" on public.units for all to anon, authenticated using (true) with check (true);
create policy "atelie_steps_all" on public.steps for all to anon, authenticated using (true) with check (true);
create policy "atelie_order_items_all" on public.order_items for all to anon, authenticated using (true) with check (true);
