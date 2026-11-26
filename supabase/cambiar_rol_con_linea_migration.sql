create or replace function public.sync_role_records_with_line(target uuid, p_linea integer)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_role public.app_role;
  v_persona integer;
  v_chofer integer;
  v_vehiculo_activo integer;
  v_vehiculo integer;
begin
  perform public.sync_role_records(target);

  select p.role into v_role
  from public.profiles p
  where p.id = target;

  if v_role is null then
    return;
  end if;

  select pe.id_persona into v_persona
  from public.persona pe
  where pe.id_usuario = target
  limit 1;

  if v_persona is null then
    return;
  end if;

  update public.control c
  set id_linea = null,
      activo = false,
      updated_at = now()
  where c.id_persona in (
    select pe.id_persona
    from public.persona pe
    where pe.id_usuario = target
  )
    and (c.id_linea is distinct from null or c.activo is distinct from false);

  if v_role = 'control' then
    update public.control c
    set id_linea = p_linea,
        activo = true,
        updated_at = now()
    where c.id_persona in (
      select pe.id_persona
      from public.persona pe
      where pe.id_usuario = target
    );
  end if;

  if v_role in ('chofer', 'transportista') then
    select c.id_chofer into v_chofer
    from public.chofer c
    where c.id_persona = v_persona
    limit 1;

    if v_chofer is not null then
      update public.chofer
      set activo = true,
          updated_at = now()
      where id_chofer = v_chofer;

      select v.id_vehiculo into v_vehiculo_activo
      from public.vehiculo v
      where v.id_chofer = v_chofer
        and v.activo
      order by v.id_vehiculo desc
      limit 1
      for update;

      update public.vehiculo
      set activo = false,
          updated_at = now()
      where id_chofer = v_chofer
        and activo is distinct from false;

      if v_vehiculo_activo is null then
        select v.id_vehiculo into v_vehiculo
        from public.vehiculo v
        where v.id_chofer = v_chofer
        order by v.id_vehiculo desc
        limit 1
        for update;
      else
        v_vehiculo := v_vehiculo_activo;
      end if;

      if v_vehiculo is null then
        insert into public.vehiculo (placa, id_chofer, id_linea, activo)
        values ('PEND-' || substr(md5(target::text), 1, 12), v_chofer, p_linea, true);
      else
        update public.vehiculo
        set id_linea = p_linea,
            activo = true,
            updated_at = now()
        where id_vehiculo = v_vehiculo;
      end if;
    end if;
  else
    update public.chofer c
    set activo = false,
        updated_at = now()
    where c.id_persona in (
      select pe.id_persona
      from public.persona pe
      where pe.id_usuario = target
    )
      and c.activo is distinct from false;

    update public.vehiculo v
    set activo = false,
        updated_at = now()
    where v.id_chofer in (
      select c.id_chofer
      from public.chofer c
      where c.id_persona in (
        select pe.id_persona
        from public.persona pe
        where pe.id_usuario = target
      )
    )
      and v.activo is distinct from false;
  end if;
end;
$fn$;

create or replace function public.admin_set_role_with_line(target uuid, new_role public.app_role, p_linea integer)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if not public.is_admin() then
    raise exception 'Solo un administrador puede cambiar roles';
  end if;

  if new_role is null then
    raise exception 'El rol es obligatorio';
  end if;

  if new_role = 'admin' then
    raise exception 'No se puede asignar el rol administrador';
  end if;

  if new_role = 'transportista' then
    raise exception 'El rol transportista no está soportado; use chofer';
  end if;

  if target = auth.uid() then
    raise exception 'Un administrador no puede cambiar su propio rol';
  end if;

  perform 1 from public.profiles where id = target for update;
  if not found then
    raise exception 'Usuario no encontrado';
  end if;

  if new_role in ('chofer', 'control') then
    if p_linea is null then
      raise exception 'El rol % requiere una línea', new_role;
    end if;

    perform 1
    from public.linea l
    where l.id_linea = p_linea
      and l.activo
    for update;

    if not found then
      raise exception 'La línea % no está activa', p_linea;
    end if;
  elsif p_linea is not null then
    raise exception 'El rol % no requiere línea', new_role;
  end if;

  update public.profiles p
  set role = new_role,
      requested_role = null
  where p.id = target
    and p.role <> 'admin';

  if not found then
    raise exception 'No se puede modificar un perfil administrador';
  end if;

  perform public.sync_role_records_with_line(target, p_linea);
end;
$fn$;

revoke all on function public.sync_role_records_with_line(uuid, integer) from public, anon, authenticated;
revoke all on function public.admin_set_role_with_line(uuid, public.app_role, integer) from public, anon, authenticated;
grant execute on function public.admin_set_role_with_line(uuid, public.app_role, integer) to authenticated;

create index if not exists vehiculo_id_chofer_activo_idx
on public.vehiculo (id_chofer)
where activo;

notify pgrst, 'reload schema';
