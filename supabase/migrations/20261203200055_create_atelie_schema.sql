create table public.orders (
  id uuid primary key default gen_random_uuid(),
  delivery_date date not null,
  title text not null,
  clients text[] not null default '{}',
  description text,
  notes text,
  amount numeric(10,2),
  notify_days integer not null default 3 check (notify_days >= 0),
  done boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.order_steps (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  label text not null,
  done boolean not null default false,
  position integer not null default 0,
  created_at timestamptz not null default now()
);

create table public.inventory_items (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  category text not null check (category in ('baloes','vinil_adesivo','fitas_confetes','estrutura_kits','outros')),
  unit text not null default 'un',
  quantity numeric(12,2) not null default 0 check (quantity >= 0),
  min_quantity numeric(12,2) not null default 0 check (min_quantity >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index orders_delivery_date_idx on public.orders (delivery_date);
create index order_steps_order_id_idx on public.order_steps (order_id, position);
create index inventory_items_category_idx on public.inventory_items (category);

create or replace function public.set_updated_at()
returns trigger language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger orders_set_updated_at before update on public.orders
  for each row execute function public.set_updated_at();
create trigger inventory_items_set_updated_at before update on public.inventory_items
  for each row execute function public.set_updated_at();

alter table public.orders enable row level security;
alter table public.order_steps enable row level security;
alter table public.inventory_items enable row level security;

-- Uso interno do atelie sem login: acesso aberto para a chave publica (anon).
create policy "atelie_orders_all" on public.orders
  for all to anon, authenticated using (true) with check (true);
create policy "atelie_order_steps_all" on public.order_steps
  for all to anon, authenticated using (true) with check (true);
create policy "atelie_inventory_all" on public.inventory_items
  for all to anon, authenticated using (true) with check (true);
