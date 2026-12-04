-- A partir daqui os dados so respondem a quem tem sessao de login valida.

-- Funcionarios: a API so pode gravar nome, telefone e e-mail.
-- Papel (role), acesso (has_access) e senha so mudam pelas funcoes do banco.
revoke insert, update on public.employees from anon, authenticated;
grant insert (name, phone, email) on public.employees to anon, authenticated;
grant update (name, phone, email) on public.employees to anon, authenticated;

do $$
declare
  r record;
  t text;
begin
  for r in
    select policyname, tablename from pg_policies
    where schemaname = 'public'
      and tablename in ('orders','order_steps','order_items','inventory_items','customers','categories','units','steps','employees')
  loop
    execute format('drop policy %I on public.%I', r.policyname, r.tablename);
  end loop;

  foreach t in array array['orders','order_steps','order_items','inventory_items','customers','categories','units','steps'] loop
    execute format(
      'create policy %I on public.%I for all to anon, authenticated using ((select public.current_employee_id()) is not null) with check ((select public.current_employee_id()) is not null)',
      'sessao_' || t, t);
  end loop;
end $$;

-- Funcionarios: qualquer usuario logado le e cadastra.
-- Edita: o administrador edita todos; funcionario comum edita a si mesmo e quem ainda nao tem acesso.
-- Exclui: somente o administrador (e nunca o proprio super usuario).
create policy employees_select on public.employees for select to anon, authenticated
  using ((select public.current_employee_id()) is not null);
create policy employees_insert on public.employees for insert to anon, authenticated
  with check ((select public.current_employee_id()) is not null);
create policy employees_update on public.employees for update to anon, authenticated
  using ((select public.is_super()) or (role <> 'super' and (not has_access or id = (select public.current_employee_id()))))
  with check ((select public.is_super()) or role <> 'super');
create policy employees_delete on public.employees for delete to anon, authenticated
  using ((select public.is_super()) and role <> 'super');
