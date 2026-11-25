begin;

do $$
declare
  v_admin uuid;
  v_target uuid;
  v_otro uuid;
  v_otro_admin uuid;
  v_linea1 integer;
  v_linea2 integer;
  v_inactiva integer;
begin
  select id into v_admin from public.profiles where role = 'admin' limit 1;
  select id into v_target from public.profiles where role = 'cliente' limit 1;
  select id into v_otro from public.profiles where role = 'cliente' and id <> v_target limit 1;
  select id into v_otro_admin from public.profiles where role = 'admin' and id <> v_admin limit 1;
  select id_linea into v_linea1 from public.linea where activo order by id_linea limit 1;
  select id_linea into v_linea2 from public.linea where activo order by id_linea limit 1 offset 1;

  if v_admin is null or v_target is null or v_otro is null or v_linea1 is null or v_linea2 is null then
    raise exception 'FAIL: faltan datos base para la prueba';
  end if;

  insert into public.linea (nombre_linea, activo)
  values ('TEST-INACTIVA-' || txid_current(), false)
  returning id_linea into v_inactiva;

  perform set_config('test.admin_uid', v_admin::text, true);
  perform set_config('test.target_uid', v_target::text, true);
  perform set_config('test.otro_uid', v_otro::text, true);
  perform set_config('test.linea1', v_linea1::text, true);
  perform set_config('test.linea2', v_linea2::text, true);
  perform set_config('test.inactiva', v_inactiva::text, true);
  perform set_config('test.otro_admin_uid', coalesce(v_otro_admin::text, ''), true);

  update public.profiles set requested_role = 'chofer' where id = v_target;

  if has_function_privilege('anon', 'public.admin_set_role_with_line(uuid,public.app_role,integer)', 'execute') then
    raise exception 'FAIL: anon puede ejecutar admin_set_role_with_line';
  end if;
  if not has_function_privilege('authenticated', 'public.admin_set_role_with_line(uuid,public.app_role,integer)', 'execute') then
    raise exception 'FAIL: authenticated no puede ejecutar admin_set_role_with_line';
  end if;
  if has_function_privilege('authenticated', 'public.sync_role_records_with_line(uuid,integer)', 'execute') then
    raise exception 'FAIL: authenticated puede ejecutar sync_role_records_with_line';
  end if;
end $$;

set local role authenticated;

do $$
declare
  v_admin uuid := current_setting('test.admin_uid')::uuid;
  v_target uuid := current_setting('test.target_uid')::uuid;
  v_otro uuid := current_setting('test.otro_uid')::uuid;
  v_otro_admin uuid := nullif(current_setting('test.otro_admin_uid'), '')::uuid;
  v_linea1 integer := current_setting('test.linea1')::integer;
  v_linea2 integer := current_setting('test.linea2')::integer;
  v_inactiva integer := current_setting('test.inactiva')::integer;
  v_chofer integer;
  v_vehiculo_nuevo integer;
  v_vehiculo_inactivo integer;
  v_vehiculo_actual integer;
  v_rol text;
  v_solicitud text;
  v_linea_actual integer;
  v_total integer;
  v_ok boolean;
begin
  perform set_config('request.jwt.claim.sub', v_admin::text, true);

  perform public.admin_set_role_with_line(v_target, 'chofer', v_linea1);

  select role::text, requested_role::text into v_rol, v_solicitud
  from public.profiles where id = v_target;
  if v_rol is distinct from 'chofer' then
    raise exception 'FAIL: el perfil no quedó como chofer';
  end if;
  if v_solicitud is not null then
    raise exception 'FAIL: requested_role no se limpió';
  end if;

  select c.id_chofer into v_chofer
  from public.chofer c
  join public.persona pe on pe.id_persona = c.id_persona
  where pe.id_usuario = v_target
  limit 1;

  if v_chofer is null then
    raise exception 'FAIL: no se creó el chofer';
  end if;
  if not exists (select 1 from public.chofer where id_chofer = v_chofer and activo) then
    raise exception 'FAIL: el chofer quedó inactivo';
  end if;

  select v.id_linea into v_linea_actual from public.vehiculo v where v.id_chofer = v_chofer limit 1;
  if v_linea_actual is distinct from v_linea1 then
    raise exception 'FAIL: el chofer no quedó en la línea elegida';
  end if;

  insert into public.vehiculo (placa, id_chofer, id_linea, activo)
  values ('PEND2-' || substr(md5(v_target::text), 1, 8), v_chofer, v_linea1, true)
  returning id_vehiculo into v_vehiculo_nuevo;

  insert into public.vehiculo (placa, id_chofer, id_linea, activo)
  values ('PEND3-' || substr(md5(v_target::text), 1, 8), v_chofer, v_linea1, false)
  returning id_vehiculo into v_vehiculo_inactivo;

  perform public.admin_set_role_with_line(v_target, 'chofer', v_linea2);

  select count(*) into v_total
  from public.vehiculo where id_chofer = v_chofer and activo;
  if v_total <> 1 then
    raise exception 'FAIL: quedaron % vehículos activos para un chofer', v_total;
  end if;
  select v.id_vehiculo, v.id_linea into v_vehiculo_actual, v_linea_actual
  from public.vehiculo v
  where v.id_chofer = v_chofer and v.activo
  limit 1;
  if v_vehiculo_actual is distinct from v_vehiculo_nuevo then
    raise exception 'FAIL: no se conservó el vehículo vigente';
  end if;
  if v_linea_actual is distinct from v_linea2 then
    raise exception 'FAIL: no se actualizó la línea del chofer';
  end if;
  if not exists (
    select 1
    from public.vehiculo
    where id_vehiculo = v_vehiculo_inactivo and activo = false
  ) then
    raise exception 'FAIL: se reactivó un vehículo inactivo';
  end if;

  perform public.admin_set_role_with_line(v_target, 'cliente', null);

  select role::text into v_rol from public.profiles where id = v_target;
  if v_rol is distinct from 'cliente' then
    raise exception 'FAIL: el perfil no quedó como cliente';
  end if;
  if exists (
    select 1
    from public.control c
    join public.persona pe on pe.id_persona = c.id_persona
    where pe.id_usuario = v_target and (c.id_linea is not null or c.activo)
  ) then
    raise exception 'FAIL: la asignación de control no se limpió';
  end if;
  if exists (
    select 1 from public.vehiculo where id_chofer = v_chofer and activo
  ) then
    raise exception 'FAIL: los vehículos del chofer anterior quedaron activos';
  end if;

  perform public.admin_set_role_with_line(v_target, 'control', v_linea2);

  select role::text into v_rol from public.profiles where id = v_target;
  if v_rol is distinct from 'control' then
    raise exception 'FAIL: el perfil no quedó como control';
  end if;
  if not exists (
    select 1
    from public.control c
    join public.persona pe on pe.id_persona = c.id_persona
    where pe.id_usuario = v_target and c.id_linea = v_linea2 and c.activo
  ) then
    raise exception 'FAIL: el control no quedó en la línea elegida';
  end if;
  if exists (select 1 from public.chofer where id_chofer = v_chofer and activo) then
    raise exception 'FAIL: el chofer anterior quedó activo';
  end if;

  perform public.admin_set_role_with_line(v_target, 'cliente', null);

  v_ok := false;
  begin
    perform public.admin_set_role_with_line(v_target, 'chofer', v_inactiva);
  exception when raise_exception then
    if sqlerrm like 'FAIL:%' then raise; end if;
    v_ok := sqlerrm like '%no está activa%';
  end;
  if not v_ok then
    raise exception 'FAIL: línea inactiva no rechazada por el motivo esperado';
  end if;

  v_ok := false;
  begin
    perform public.admin_set_role_with_line(v_target, 'chofer', null);
  exception when raise_exception then
    if sqlerrm like 'FAIL:%' then raise; end if;
    v_ok := sqlerrm like '%requiere una línea%';
  end;
  if not v_ok then
    raise exception 'FAIL: chofer sin línea no rechazado por el motivo esperado';
  end if;

  v_ok := false;
  begin
    perform public.admin_set_role_with_line(v_target, 'cliente', v_linea1);
  exception when raise_exception then
    if sqlerrm like 'FAIL:%' then raise; end if;
    v_ok := sqlerrm like '%El rol cliente no requiere línea%';
  end;
  if not v_ok then
    raise exception 'FAIL: cliente con línea no rechazado por el motivo esperado';
  end if;

  v_ok := false;
  begin
    perform public.admin_set_role_with_line(v_target, 'admin', v_linea1);
  exception when raise_exception then
    if sqlerrm like 'FAIL:%' then raise; end if;
    v_ok := sqlerrm like '%No se puede asignar el rol administrador%';
  end;
  if not v_ok then
    raise exception 'FAIL: asignar admin no rechazado por el motivo esperado';
  end if;

  v_ok := false;
  begin
    perform public.admin_set_role_with_line(v_target, 'transportista', null);
  exception when raise_exception then
    if sqlerrm like 'FAIL:%' then raise; end if;
    v_ok := sqlerrm like '%El rol transportista no está soportado; use chofer%';
  end;
  if not v_ok then
    raise exception 'FAIL: transportista no rechazado por el motivo esperado';
  end if;

  v_ok := false;
  begin
    perform public.admin_set_role_with_line(v_target, null, null);
  exception when raise_exception then
    if sqlerrm like 'FAIL:%' then raise; end if;
    v_ok := sqlerrm like '%El rol es obligatorio%';
  end;
  if not v_ok then
    raise exception 'FAIL: rol nulo no rechazado por el motivo esperado';
  end if;

  v_ok := false;
  begin
    perform public.admin_set_role_with_line(gen_random_uuid(), 'cliente', null);
  exception when raise_exception then
    if sqlerrm like 'FAIL:%' then raise; end if;
    v_ok := sqlerrm like '%Usuario no encontrado%';
  end;
  if not v_ok then
    raise exception 'FAIL: target inexistente no rechazado por el motivo esperado';
  end if;

  if v_otro_admin is not null then
    v_ok := false;
    begin
      perform public.admin_set_role_with_line(v_otro_admin, 'cliente', null);
    exception when raise_exception then
      if sqlerrm like 'FAIL:%' then raise; end if;
      v_ok := sqlerrm like '%No se puede modificar un perfil administrador%';
    end;
    if not v_ok then
      raise exception 'FAIL: modificar otro admin no rechazado por el motivo esperado';
    end if;
    if (select role::text from public.profiles where id = v_otro_admin) is distinct from 'admin' then
      raise exception 'FAIL: otro administrador fue modificado';
    end if;
  end if;

  v_ok := false;
  begin
    perform public.admin_set_role_with_line(v_admin, 'cliente', null);
  exception when raise_exception then
    if sqlerrm like 'FAIL:%' then raise; end if;
    v_ok := sqlerrm like '%su propio rol%';
  end;
  if not v_ok then
    raise exception 'FAIL: autocambio del admin no rechazado por el motivo esperado';
  end if;
  if (select role::text from public.profiles where id = v_admin) is distinct from 'admin' then
    raise exception 'FAIL: el administrador cambió su propio rol';
  end if;

  perform set_config('request.jwt.claim.sub', v_target::text, true);
  v_ok := false;
  begin
    perform public.admin_set_role_with_line(v_otro, 'control', v_linea1);
  exception when raise_exception then
    if sqlerrm like 'FAIL:%' then raise; end if;
    v_ok := sqlerrm like '%Solo un administrador puede cambiar roles%';
  end;
  if not v_ok then
    raise exception 'FAIL: no-admin no rechazado por el motivo esperado';
  end if;

  select role::text into v_rol from public.profiles where id = v_target;
  if v_rol is distinct from 'cliente' then
    raise exception 'FAIL: una validación fallida modificó el perfil';
  end if;
end $$;

reset role;

update public.profiles p
set requested_role = 'chofer'
where p.id = current_setting('test.target_uid')::uuid;

select set_config('request.jwt.claim.sub', current_setting('test.admin_uid'), true);

set local role authenticated;

do $$
declare
  v_target uuid := current_setting('test.target_uid')::uuid;
  v_rol text;
begin
  perform public.decide_request(v_target, true);

  select role::text into v_rol from public.profiles where id = v_target;
  if v_rol is distinct from 'chofer' then
    raise exception 'FAIL: decide_request no aprobó el rol chofer';
  end if;
  if not exists (
    select 1
    from public.vehiculo v
    join public.chofer c on c.id_chofer = v.id_chofer
    join public.persona pe on pe.id_persona = c.id_persona
    where pe.id_usuario = v_target and v.activo
  ) then
    raise exception 'FAIL: decide_request no creó vehículo activo para el chofer';
  end if;
end $$;

select set_config('request.jwt.claim.sub', current_setting('test.admin_uid'), true);

set local role authenticated;

do $$
declare
  v_target uuid := current_setting('test.target_uid')::uuid;
begin
  perform public.admin_set_role_with_line(v_target, 'cliente', null);
end $$;

reset role;

update public.profiles p
set requested_role = 'transportista'
where p.id = current_setting('test.target_uid')::uuid;

select set_config('request.jwt.claim.sub', current_setting('test.admin_uid'), true);

set local role authenticated;

do $$
declare
  v_target uuid := current_setting('test.target_uid')::uuid;
  v_rol text;
begin
  perform public.decide_request(v_target, true);

  select role::text into v_rol from public.profiles where id = v_target;
  if v_rol is distinct from 'transportista' then
    raise exception 'FAIL: decide_request no aprobó el rol transportista';
  end if;
  if not exists (
    select 1
    from public.vehiculo v
    join public.chofer c on c.id_chofer = v.id_chofer
    join public.persona pe on pe.id_persona = c.id_persona
    where pe.id_usuario = v_target and v.activo
  ) then
    raise exception 'FAIL: decide_request no creó vehículo activo para transportista';
  end if;
end $$;

rollback;

select 'OK: cambiar rol con línea y decide_request con vehículo' as resultado;
