begin;

do $$
declare
  v_admin uuid;
  v_target uuid;
  v_linea1 integer;
  v_linea2 integer;
  v_ruta integer;
  v_control integer;
  v_otro_chofer integer;
  v_otro_vehiculo integer;
begin
  select id into v_admin from public.profiles where role = 'admin' limit 1;
  select id into v_target from public.profiles where role = 'cliente' limit 1;
  select id_linea into v_linea1 from public.linea where activo order by id_linea limit 1;
  select id_linea into v_linea2 from public.linea where activo order by id_linea limit 1 offset 1;
  select id_ruta into v_ruta from public.ruta order by id_ruta limit 1;
  select id_control into v_control from public.control order by id_control limit 1;
  select id_chofer into v_otro_chofer from public.chofer order by id_chofer limit 1;
  select id_vehiculo into v_otro_vehiculo from public.vehiculo order by id_vehiculo limit 1;

  if v_admin is null or v_target is null or v_linea1 is null or v_linea2 is null
     or v_ruta is null or v_control is null or v_otro_chofer is null or v_otro_vehiculo is null then
    raise exception 'FAIL: faltan datos base para la prueba';
  end if;

  perform set_config('test.admin_uid', v_admin::text, true);
  perform set_config('test.target_uid', v_target::text, true);
  perform set_config('test.linea1', v_linea1::text, true);
  perform set_config('test.linea2', v_linea2::text, true);
  perform set_config('test.ruta', v_ruta::text, true);
  perform set_config('test.control', v_control::text, true);
  perform set_config('test.otro_chofer', v_otro_chofer::text, true);
  perform set_config('test.otro_vehiculo', v_otro_vehiculo::text, true);

  if has_function_privilege('anon', 'public.snapshot_and_clear_old_role(uuid,public.app_role,public.app_role,text)', 'execute') then
    raise exception 'FAIL: anon puede ejecutar snapshot_and_clear_old_role';
  end if;
  if has_function_privilege('authenticated', 'public.snapshot_and_clear_old_role(uuid,public.app_role,public.app_role,text)', 'execute') then
    raise exception 'FAIL: authenticated puede ejecutar snapshot_and_clear_old_role';
  end if;
  if not has_table_privilege('authenticated', 'public.historial_cambio_rol', 'select') then
    raise exception 'FAIL: authenticated no puede consultar historial_cambio_rol';
  end if;
  if has_table_privilege('anon', 'public.historial_cambio_rol', 'select') then
    raise exception 'FAIL: anon puede consultar historial_cambio_rol';
  end if;
end $$;

set local role authenticated;

do $$
declare
  v_admin uuid := current_setting('test.admin_uid')::uuid;
  v_target uuid := current_setting('test.target_uid')::uuid;
  v_linea1 integer := current_setting('test.linea1')::integer;
  v_control integer := current_setting('test.control')::integer;
  v_chofer integer;
  v_vehiculo integer;
  v_hcc integer;
  v_licencia text;
  v_vehiculos integer;
  v_id_chofer_hcc integer;
  v_snapshot_chofer integer;
  v_licencia_snapshot text;
  v_nombre_chofer_snapshot text;
  v_detalle text;
begin
  perform set_config('request.jwt.claim.sub', v_admin::text, true);

  perform public.admin_set_role_with_line(v_target, 'chofer', v_linea1);

  select c.id_chofer into v_chofer
  from public.chofer c
  join public.persona pe on pe.id_persona = c.id_persona
  where pe.id_usuario = v_target
  limit 1;
  if v_chofer is null then
    raise exception 'FAIL: no se creó el chofer de prueba';
  end if;

  insert into public.vehiculo (placa, id_chofer, id_linea, activo)
  values ('TESTCLR-' || substr(md5(v_target::text), 1, 8), v_chofer, v_linea1, true)
  returning id_vehiculo into v_vehiculo;

  insert into public.historial_chofer_control
    (id_chofer, id_control, fecha_hora, estado_reporte, observacion)
  values (v_chofer, v_control, now(), 'salida', 'TEST limpieza chofer')
  returning id_historial_cc into v_hcc;

  perform set_config('request.jwt.claim.sub', v_target::text, true);
  if exists (select 1 from public.historial_cambio_rol) then
    raise exception 'FAIL: un no administrador puede ver cambios de rol';
  end if;
  perform set_config('request.jwt.claim.sub', v_admin::text, true);

  perform public.admin_set_role_with_line(v_target, 'cliente', null);

  if exists (select 1 from public.chofer where id_chofer = v_chofer) then
    raise exception 'FAIL: el registro de chofer no se borró';
  end if;
  if exists (select 1 from public.vehiculo where id_vehiculo = v_vehiculo) then
    raise exception 'FAIL: el vehículo del chofer no se borró';
  end if;
  if not exists (
    select 1
    from public.cliente cl
    join public.persona pe on pe.id_persona = cl.id_persona
    where pe.id_usuario = v_target
  ) then
    raise exception 'FAIL: se borró información de cliente';
  end if;
  if not exists (
    select 1
    from public.historial_cambio_rol
    where id_usuario = v_target
      and rol_anterior = 'chofer'
      and rol_nuevo = 'cliente'
  ) then
    raise exception 'FAIL: no se registró el cambio de chofer a cliente';
  end if;

  select datos_chofer->>'licencia', jsonb_array_length(datos_vehiculos)
  into v_licencia, v_vehiculos
  from public.historial_cambio_rol
  where id_usuario = v_target
    and rol_anterior = 'chofer'
    and rol_nuevo = 'cliente'
  order by id_historial desc
  limit 1;
  if v_licencia is null or coalesce(v_vehiculos, 0) < 1 then
    raise exception 'FAIL: el snapshot de chofer o vehículos está incompleto';
  end if;

  select id_chofer, id_chofer_snapshot, licencia_snapshot, nombre_chofer_snapshot, descripcion_cambio
  into v_id_chofer_hcc, v_snapshot_chofer, v_licencia_snapshot, v_nombre_chofer_snapshot, v_detalle
  from public.historial_chofer_control
  where id_historial_cc = v_hcc;
  if v_id_chofer_hcc is not null then
    raise exception 'FAIL: el historial quedó ligado al chofer borrado';
  end if;
  if v_snapshot_chofer is distinct from v_chofer or v_licencia_snapshot is null
     or v_nombre_chofer_snapshot is null then
    raise exception 'FAIL: el historial de chofer no conserva el snapshot';
  end if;
  if v_detalle not like '%chofer%' or v_detalle not like '%cliente%' then
    raise exception 'FAIL: el historial no describe el cambio de rol';
  end if;
end $$;

reset role;

update public.profiles
set requested_role = 'chofer'
where id = current_setting('test.target_uid')::uuid;

select set_config('request.jwt.claim.sub', current_setting('test.admin_uid'), true);

set local role authenticated;

do $$
declare
  v_admin uuid := current_setting('test.admin_uid')::uuid;
  v_target uuid := current_setting('test.target_uid')::uuid;
  v_linea1 integer := current_setting('test.linea1')::integer;
  v_ruta integer := current_setting('test.ruta')::integer;
  v_otro_vehiculo integer := current_setting('test.otro_vehiculo')::integer;
  v_chofer integer;
  v_hv integer;
  v_ok boolean;
begin
  perform set_config('request.jwt.claim.sub', v_admin::text, true);
  perform public.decide_request(v_target, true);

  select c.id_chofer into v_chofer
  from public.chofer c
  join public.persona pe on pe.id_persona = c.id_persona
  where pe.id_usuario = v_target
  limit 1;
  if v_chofer is null then
    raise exception 'FAIL: decide_request no creó el chofer de prueba';
  end if;

  insert into public.historial_vehiculo_viaje
    (id_vehiculo, id_ruta, id_chofer, fecha_inicio, cantidad_pasajeros)
  values (v_otro_vehiculo, v_ruta, v_chofer, now(), 1)
  returning id_historial_viaje into v_hv;

  v_ok := false;
  begin
    perform public.admin_set_role_with_line(v_target, 'cliente', null);
  exception when raise_exception then
    if sqlerrm like 'FAIL:%' then raise; end if;
    v_ok := sqlerrm like '%viajes registrados%';
  end;
  if not v_ok then
    raise exception 'FAIL: el cambio con viajes en historial no se bloqueó';
  end if;
  if (select role::text from public.profiles where id = v_target) is distinct from 'chofer' then
    raise exception 'FAIL: el cambio bloqueado modificó el perfil';
  end if;
  if not exists (select 1 from public.chofer where id_chofer = v_chofer) then
    raise exception 'FAIL: el cambio bloqueó y además borró el chofer';
  end if;
end $$;

reset role;

delete from public.historial_vehiculo_viaje
where id_historial_viaje in (
  select id_historial_viaje
  from public.historial_vehiculo_viaje
  where id_chofer in (
    select c.id_chofer
    from public.chofer c
    join public.persona pe on pe.id_persona = c.id_persona
    where pe.id_usuario = current_setting('test.target_uid')::uuid
  )
);

select set_config('request.jwt.claim.sub', current_setting('test.admin_uid'), true);

set local role authenticated;

do $$
declare
  v_admin uuid := current_setting('test.admin_uid')::uuid;
  v_target uuid := current_setting('test.target_uid')::uuid;
  v_linea2 integer := current_setting('test.linea2')::integer;
  v_ruta integer := current_setting('test.ruta')::integer;
  v_control integer;
  v_otro_chofer integer := current_setting('test.otro_chofer')::integer;
  v_otro_vehiculo integer := current_setting('test.otro_vehiculo')::integer;
  v_hcc integer;
  v_hv integer;
  v_ok boolean;
  v_id_control_hcc integer;
  v_snapshot_control integer;
  v_detalle_hcc text;
  v_id_control_hv integer;
  v_snapshot_control_hv integer;
begin
  perform set_config('request.jwt.claim.sub', v_admin::text, true);

  perform public.admin_set_role_with_line(v_target, 'control', v_linea2);

  select c.id_control into v_control
  from public.control c
  join public.persona pe on pe.id_persona = c.id_persona
  where pe.id_usuario = v_target
  limit 1;
  if v_control is null then
    raise exception 'FAIL: no se creó el control de prueba';
  end if;

  insert into public.historial_chofer_control
    (id_chofer, id_control, fecha_hora, estado_reporte, observacion)
  values (v_otro_chofer, v_control, now(), 'llegada', 'TEST limpieza control')
  returning id_historial_cc into v_hcc;

  insert into public.historial_vehiculo_viaje
    (id_vehiculo, id_ruta, id_chofer, id_control, fecha_inicio, cantidad_pasajeros)
  values (v_otro_vehiculo, v_ruta, v_otro_chofer, v_control, now(), 1)
  returning id_historial_viaje into v_hv;

  insert into public.multa (id_chofer, id_control, motivo, monto)
  values (v_otro_chofer, v_control, 'TEST bloqueo control', 10);

  v_ok := false;
  begin
    perform public.admin_set_role_with_line(v_target, 'cliente', null);
  exception when raise_exception then
    if sqlerrm like 'FAIL:%' then raise; end if;
    v_ok := sqlerrm like '%multas registradas%';
  end;
  if not v_ok then
    raise exception 'FAIL: el cambio de control con multas no se bloqueó';
  end if;
end $$;

reset role;

delete from public.multa
where motivo = 'TEST bloqueo control';

select set_config('request.jwt.claim.sub', current_setting('test.admin_uid'), true);

set local role authenticated;

do $$
declare
  v_admin uuid := current_setting('test.admin_uid')::uuid;
  v_target uuid := current_setting('test.target_uid')::uuid;
  v_control integer;
  v_hcc integer;
  v_hv integer;
  v_id_control_hcc integer;
  v_snapshot_control integer;
  v_detalle_hcc text;
  v_id_control_hv integer;
  v_snapshot_control_hv integer;
  v_linea_snapshot integer;
  v_nombre_control_snapshot text;
begin
  perform set_config('request.jwt.claim.sub', v_admin::text, true);

  select c.id_control into v_control
  from public.control c
  join public.persona pe on pe.id_persona = c.id_persona
  where pe.id_usuario = v_target
  limit 1;

  select id_historial_cc into v_hcc
  from public.historial_chofer_control
  where observacion = 'TEST limpieza control'
  order by id_historial_cc desc
  limit 1;

  select id_historial_viaje into v_hv
  from public.historial_vehiculo_viaje
  where id_control = v_control
  order by id_historial_viaje desc
  limit 1;

  perform public.admin_set_role_with_line(v_target, 'cliente', null);

  if exists (select 1 from public.control where id_control = v_control) then
    raise exception 'FAIL: el registro de control no se borró';
  end if;
  if not exists (
    select 1
    from public.historial_cambio_rol
    where id_usuario = v_target
      and rol_anterior = 'control'
      and rol_nuevo = 'cliente'
  ) then
    raise exception 'FAIL: no se registró el cambio de control a cliente';
  end if;

  select id_control, id_control_snapshot, descripcion_cambio
  into v_id_control_hcc, v_snapshot_control, v_detalle_hcc
  from public.historial_chofer_control
  where id_historial_cc = v_hcc;
  if v_id_control_hcc is not null then
    raise exception 'FAIL: el historial quedó ligado al control borrado';
  end if;
  if v_snapshot_control is distinct from v_control then
    raise exception 'FAIL: el historial de control no conserva el snapshot';
  end if;
  if v_detalle_hcc not like '%control%' or v_detalle_hcc not like '%cliente%' then
    raise exception 'FAIL: el historial de control no describe el cambio';
  end if;

  select id_control, id_control_snapshot, id_linea_snapshot, nombre_control_snapshot
  into v_id_control_hv, v_snapshot_control_hv, v_linea_snapshot, v_nombre_control_snapshot
  from public.historial_vehiculo_viaje
  where id_historial_viaje = v_hv;
  if v_id_control_hv is not null then
    raise exception 'FAIL: el viaje quedó ligado al control borrado';
  end if;
  if v_snapshot_control_hv is distinct from v_control then
    raise exception 'FAIL: el viaje no conserva el snapshot del control';
  end if;
  if v_linea_snapshot is null or v_nombre_control_snapshot is null then
    raise exception 'FAIL: el viaje no conserva línea ni nombre del control';
  end if;
end $$;

rollback;

select 'OK: cambio de rol borra especialización, conserva historial y auditoría' as resultado;
