-- Repovoa as encomendas de exemplo no modelo novo, somente se a tabela estiver vazia.
do $$
declare
  oid uuid;
  cid uuid;
  r record;
begin
  if exists (select 1 from public.orders) then
    return;
  end if;

  insert into public.customers (name)
    select n from unnest(array['Fiama','Naiara','Deane','Geniane','Valdelúcia','Laianny','Mairla','Leidiana','Dalva','Geicy','Leydinete','Cruizinha']) n
    on conflict do nothing;

  for r in
    select * from (values
      (date '2026-12-05', 'Confra 2026', 'Fiama', 'Balão personalizado, arranjo médio c/ confete.', null::numeric),
      (date '2026-12-11', 'Formatura Pedagogia', 'Naiara',
        E'Balões personalizados. Demais clientes: Deane, Geniane, Valdelúcia, Laianny, Mairla, Leidiana.\nMini arranjo de mesa com mini balões, tema "Naiara Noronha / PEDAGOGIA". Valor da Naiara: R$ 42,00.', 42.00),
      (date '2026-12-12', 'Hello Kitty', 'Dalva', 'Festa na mesa. Kit com escada.', null),
      (date '2026-12-18', 'Guerreiras K-pop', 'Geicy', 'Festa na mesa. Kit R$ 110,00.', 110.00),
      (date '2026-12-24', 'Balões encapsulado', 'Leydinete', null, null),
      (date '2026-12-30', 'Balões encapsulado', 'Cruizinha', null, null)
    ) as t(delivery_date, theme, customer, notes, amount)
  loop
    select id into cid from public.customers where lower(name) = lower(r.customer);
    insert into public.orders (delivery_date, theme, customer_id, notes, amount, notify_days)
    values (r.delivery_date, r.theme, cid, r.notes, r.amount, 3)
    returning id into oid;

    insert into public.order_steps (order_id, step_id, position)
    select oid, (select s.id from public.steps s where s.name = t.name order by s.created_at limit 1), t.ord
    from unnest(array['Confirmar pedido e detalhes','Separar materiais','Produzir / montar','Conferir e embalar','Entregar']) with ordinality as t(name, ord);
  end loop;
end $$;
