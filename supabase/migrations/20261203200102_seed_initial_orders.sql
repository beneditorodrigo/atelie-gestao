do $$
declare
  oid uuid;
  r record;
begin
  if exists (select 1 from public.orders) then
    return;
  end if;

  for r in
    select * from (values
      (date '2026-12-05', 'Balão personalizado, arranjo médio c/ confete: Confra 2026', array['Fiama'], null::text, null::text, null::numeric),
      (date '2026-12-11', 'Balões personalizados, formatura pedagogia', array['Naiara','Deane','Geniane','Valdelúcia','Laianny','Mairla','Leidiana'],
        null, 'Inclui mini arranjo de mesa com mini balões, tema "Naiara Noronha / PEDAGOGIA". Valor da Naiara: R$ 42,00.', 42.00),
      (date '2026-12-12', 'Festa na mesa, tema Hello Kitty. Kit com escada', array['Dalva'], null, null, null),
      (date '2026-12-18', 'Festa na mesa, tema Guerreiras K-pop. Kit R$ 110,00', array['Geicy'], null, null, 110.00),
      (date '2026-12-24', 'Balões encapsulado', array['Leydinete'], null, null, null),
      (date '2026-12-30', 'Balões encapsulado', array['Cruizinha'], null, null, null)
    ) as t(delivery_date, title, clients, description, notes, amount)
  loop
    insert into public.orders (delivery_date, title, clients, description, notes, amount, notify_days)
    values (r.delivery_date, r.title, r.clients, r.description, r.notes, r.amount, 3)
    returning id into oid;

    insert into public.order_steps (order_id, label, position)
    select oid, s.label, s.pos
    from (values
      ('Confirmar pedido e detalhes', 1),
      ('Separar materiais', 2),
      ('Produzir / montar', 3),
      ('Conferir e embalar', 4),
      ('Entregar', 5)
    ) as s(label, pos);
  end loop;
end $$;
