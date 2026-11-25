create or replace function public.sync_role_records(target uuid)
returns void
language plpgsql
security definer
set search_path = public
as $fn$
declare
  v_role_text text;
  v_nombre text;
  v_email text;
  v_persona integer;
  v_linea integer;
begin
  select role::text, full_name into v_role_text, v_nombre
  from public.profiles where id = target;
  if v_role_text is null then
    return;
  end if;

  select email::text into v_email from auth.users where id = target;

  insert into public.usuario (id_usuario, email)
  values (target, coalesce(v_email, ''))
  on conflict (id_usuario) do update
    set email = excluded.email, updated_at = now();

  select id_persona into v_persona
  from public.persona where id_usuario = target limit 1;

  if v_persona is null then
    insert into public.persona (id_usuario, nombre, activo)
    values (target, coalesce(nullif(v_nombre, ''), split_part(coalesce(v_email, ''), '@', 1)), true)
    returning id_persona into v_persona;
  end if;

  insert into public.cliente (id_persona, tipo_cliente, activo)
  select v_persona, 'normal', true
   where not exists (select 1 from public.cliente c where c.id_persona = v_persona);

  if v_role_text in ('chofer', 'transportista') then
    insert into public.chofer (id_persona, licencia, activo)
    select v_persona, 'AUTO-' || replace(target::text, '-', ''), true
     where not exists (select 1 from public.chofer c where c.id_persona = v_persona);
  end if;

  if v_role_text = 'control' then
    if not exists (select 1 from public.control c where c.id_persona = v_persona) then
      select id_linea into v_linea
        from public.linea where activo order by id_linea limit 1;
      insert into public.control (id_persona, id_admin, id_linea, activo)
      values (v_persona, null, v_linea, true);
    end if;
  end if;
end;
$fn$;

revoke all on function public.sync_role_records(uuid) from public, anon;
grant execute on function public.sync_role_records(uuid) to authenticated;

create or replace function public.sync_role_records_with_line(target uuid, p_linea integer)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_role_text text;
  v_persona integer;
  v_chofer integer;
  v_vehiculo_activo integer;
  v_vehiculo integer;
begin
  perform public.sync_role_records(target);

  select p.role::text into v_role_text
  from public.profiles p
  where p.id = target;

  if v_role_text is null then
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

  if v_role_text = 'control' then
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

  if v_role_text in ('chofer', 'transportista') then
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

revoke all on function public.sync_role_records_with_line(uuid, integer) from public, anon, authenticated;

create or replace function public.admin_set_role(target uuid, new_role public.app_role)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_linea integer;
begin
  if auth.uid() is null or not public.is_admin() then
    raise exception 'Solo un administrador puede asignar roles';
  end if;

  if new_role in ('chofer', 'control') then
    select l.id_linea into v_linea
    from public.linea l
    where l.activo
    order by l.id_linea
    limit 1;
    if v_linea is null then
      raise exception 'No hay línea activa para asignar el rol %', new_role;
    end if;
  else
    v_linea := null;
  end if;

  perform public.admin_set_role_with_line(target, new_role, v_linea);
end;
$fn$;

revoke all on function public.admin_set_role(uuid, public.app_role) from public, anon, authenticated;
grant execute on function public.admin_set_role(uuid, public.app_role) to authenticated;

create or replace function public.decide_request(target uuid, approve boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_role_text text;
  v_linea integer;
begin
  if not public.can_manage_requests() then
    raise exception 'Solo un administrador o control puede decidir solicitudes';
  end if;

  select requested_role::text into v_role_text
  from public.profiles
  where id = target;

  update public.profiles
     set role = case when approve then requested_role else role end,
         requested_role = null
   where id = target and requested_role is not null;

  if not found then
    return;
  end if;

  if not approve then
    return;
  end if;

  if v_role_text in ('chofer', 'transportista', 'control') then
    if public.is_admin() then
      select l.id_linea into v_linea
      from public.linea l
      where l.activo
      order by l.id_linea
      limit 1;
    else
      select c.id_linea into v_linea
      from public.control c
      where c.id_control = public.my_control_id()
        and c.activo
      limit 1;
    end if;

    if v_linea is null then
      raise exception 'No hay línea activa para aprobar el rol %', v_role_text;
    end if;

    perform public.sync_role_records_with_line(target, v_linea);
  else
    perform public.sync_role_records(target);
  end if;
end;
$fn$;

revoke all on function public.decide_request(uuid, boolean) from public, anon, authenticated;
grant execute on function public.decide_request(uuid, boolean) to authenticated;

create or replace function public.admin_save_driver_vehicle(target uuid, p_license text, p_plate text, p_type text, p_description text, p_seats integer, p_line integer)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_role_text text;
  v_persona integer;
  v_chofer integer;
  v_vehiculo integer;
  v_ocupados integer;
begin
  if auth.uid() is null or not public.is_admin() then
    raise exception 'Solo un administrador puede editar datos de chofer';
  end if;

  if target = auth.uid() then
    raise exception 'Un administrador no puede editar sus propios datos de chofer';
  end if;

  perform 1 from public.profiles where id = target for update;
  if not found then
    raise exception 'Usuario no encontrado';
  end if;

  select role::text into v_role_text from public.profiles where id = target;
  if v_role_text not in ('chofer', 'transportista') then
    raise exception 'El usuario seleccionado no es chofer';
  end if;

  if p_license is null or length(trim(p_license)) not between 1 and 50
     or upper(trim(p_license)) like 'AUTO-%' then
    raise exception 'Escribe la licencia real (máximo 50 caracteres)';
  end if;
  if p_plate is null or length(trim(p_plate)) not between 1 and 20
     or upper(trim(p_plate)) like 'PEND-%' then
    raise exception 'Escribe una placa válida (máximo 20 caracteres)';
  end if;
  if p_type is null or p_type not in ('Trufi', 'Micro', 'Coaster') then
    raise exception 'Selecciona Trufi, Micro o Coaster';
  end if;
  if p_description is null or length(trim(p_description)) not between 1 and 500 then
    raise exception 'Describe el vehículo (máximo 500 caracteres)';
  end if;
  if p_seats is null or p_seats not between 1 and 100 then
    raise exception 'La capacidad debe estar entre 1 y 100 asientos';
  end if;
  if not exists (select 1 from public.linea l where l.id_linea = p_line and l.activo) then
    raise exception 'Selecciona una línea activa';
  end if;

  perform public.sync_role_records_with_line(target, p_line);

  select pe.id_persona into v_persona
  from public.persona pe
  where pe.id_usuario = target
  limit 1;
  if v_persona is null then
    raise exception 'El usuario no tiene persona asociada';
  end if;

  select c.id_chofer into v_chofer
  from public.chofer c
  where c.id_persona = v_persona
  limit 1
  for update;
  if v_chofer is null then
    raise exception 'El usuario aún no tiene registro de chofer';
  end if;

  select v.id_vehiculo, v.asientos_ocupados
  into v_vehiculo, v_ocupados
  from public.vehiculo v
  where v.id_chofer = v_chofer
    and v.activo
  order by v.id_vehiculo desc
  limit 1
  for update;

  if v_vehiculo is null then
    raise exception 'El chofer no tiene vehículo activo';
  end if;
  if v_ocupados > p_seats then
    raise exception 'La capacidad no puede ser menor que los asientos ocupados';
  end if;

  update public.chofer
  set licencia = trim(p_license),
      updated_at = now()
  where id_chofer = v_chofer;

  update public.vehiculo
  set placa = upper(trim(p_plate)),
      id_linea = p_line,
      tipo_vehiculo = p_type,
      descripcion = trim(p_description),
      asientos_totales = p_seats,
      updated_at = now()
  where id_vehiculo = v_vehiculo;
end;
$fn$;

revoke all on function public.admin_save_driver_vehicle(uuid, text, text, text, text, integer, integer) from public, anon, authenticated;
grant execute on function public.admin_save_driver_vehicle(uuid, text, text, text, text, integer, integer) to authenticated;
