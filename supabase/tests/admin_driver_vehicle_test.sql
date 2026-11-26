begin;
do $$
declare admin_id uuid; target_id uuid; line_id integer; target_chofer_id integer;
begin
  select p.id into admin_id from public.profiles p where p.role = 'admin' limit 1;
  select p.id into target_id from public.profiles p where p.role = 'chofer' limit 1;
  select c.id_chofer into target_chofer_id from public.chofer c
    join public.persona pe on pe.id_persona = c.id_persona
    where pe.id_usuario = target_id limit 1;
  select l.id_linea into line_id from public.linea l where l.activo order by l.id_linea limit 1;

  if admin_id is null then raise exception 'Se necesita una cuenta admin para la prueba'; end if;
  if target_id is null then raise exception 'Se necesita una cuenta chofer para la prueba'; end if;
  if line_id is null then raise exception 'Se necesita una línea activa para la prueba'; end if;
  if target_chofer_id is null then raise exception 'El chofer de prueba no tiene registro de chofer'; end if;

  perform set_config('test.admin_driver_chofer', target_chofer_id::text, true);
  perform set_config('test.admin_driver_admin', admin_id::text, true);
  perform set_config('test.admin_driver_target', target_id::text, true);
  perform set_config('test.admin_driver_line', line_id::text, true);
  perform set_config('request.jwt.claim.sub', admin_id::text, true);

  if to_regprocedure('public.admin_save_driver_vehicle(uuid,text,text,text,text,integer,integer)') is null then
    raise exception 'Falta la RPC public.admin_save_driver_vehicle';
  end if;
  if has_function_privilege('anon', 'public.admin_save_driver_vehicle(uuid,text,text,text,text,integer,integer)', 'execute') then
    raise exception 'anon puede editar datos de chofer';
  end if;
  if not has_function_privilege('authenticated', 'public.admin_save_driver_vehicle(uuid,text,text,text,text,integer,integer)', 'execute') then
    raise exception 'authenticated no puede ejecutar la RPC de chofer';
  end if;
end $$;

set local role authenticated;

do $$
declare
  admin_id uuid := current_setting('test.admin_driver_admin')::uuid;
  target_id uuid := current_setting('test.admin_driver_target')::uuid;
  line_id integer := current_setting('test.admin_driver_line')::integer;
  target_chofer_id integer := current_setting('test.admin_driver_chofer')::integer;
  license text := 'TEST-LIC-' || txid_current();
  plate text := 'TEST-' || txid_current();
  plate2 text := 'TEST2-' || txid_current();
  vehicle_id integer;
  before_count integer;
  after_count integer;
  license_guardada text;
  placa_guardada text;
  tipo_guardado text;
  descripcion_guardada text;
  asientos_guardados integer;
  linea_guardada integer;
  second_vehicle_id integer;
  edited_vehicle_id integer;
begin
  before_count := (select count(*) from public.vehiculo v where v.id_chofer = target_chofer_id);
  update public.vehiculo v
  set asientos_ocupados = 0
  where v.id_chofer = target_chofer_id and v.activo;

  perform public.admin_save_driver_vehicle(target_id, license, plate, 'Coaster', 'Vehículo de prueba admin', 20, line_id);

  after_count := (select count(*) from public.vehiculo v where v.id_chofer = target_chofer_id);
  if after_count <> greatest(before_count, 1) then raise exception 'La RPC duplicó el vehículo'; end if;

  select c.licencia into license_guardada
  from public.chofer c
  join public.persona pe on pe.id_persona = c.id_persona
  where pe.id_usuario = target_id;
  if license_guardada is distinct from license then raise exception 'No se guardó la licencia'; end if;

  select v.id_vehiculo, v.placa, v.tipo_vehiculo, v.descripcion, v.asientos_totales, v.id_linea
  into vehicle_id, placa_guardada, tipo_guardado, descripcion_guardada, asientos_guardados, linea_guardada
  from public.vehiculo v
  where v.id_chofer = target_chofer_id and v.activo
  order by v.id_vehiculo desc
  limit 1;

  if vehicle_id is null then raise exception 'No quedó vehículo activo'; end if;
  if placa_guardada is distinct from upper(plate) then raise exception 'No se guardó la placa'; end if;
  if tipo_guardado is distinct from 'Coaster' then raise exception 'No se guardó el tipo'; end if;
  if descripcion_guardada is distinct from 'Vehículo de prueba admin' then raise exception 'No se guardó la descripción'; end if;
  if asientos_guardados is distinct from 20 then raise exception 'No se guardó la capacidad'; end if;
  if linea_guardada is distinct from line_id then raise exception 'No se guardó la línea'; end if;

  insert into public.vehiculo (placa, id_chofer, id_linea, activo)
  values ('EXTRA-' || txid_current(), target_chofer_id, line_id, true)
  returning id_vehiculo into second_vehicle_id;
  perform public.admin_save_driver_vehicle(target_id, license, plate2, 'Micro', 'Prueba multi-vehículo', 20, line_id);
  select v.id_vehiculo into edited_vehicle_id
  from public.vehiculo v
  where v.id_chofer = target_chofer_id and v.activo
  order by v.id_vehiculo desc
  limit 1;
  if edited_vehicle_id is distinct from second_vehicle_id then raise exception 'Editó un vehículo distinto al canónico'; end if;
  if exists (select 1 from public.vehiculo v where v.id_vehiculo = vehicle_id and v.activo) then
    raise exception 'No se desactivó el vehículo anterior';
  end if;
  vehicle_id := second_vehicle_id;

  begin
    perform public.admin_save_driver_vehicle(target_id, 'AUTO-' || txid_current(), plate, 'Micro', 'Prueba', 20, line_id);
    raise exception 'FAIL: aceptó licencia placeholder';
  exception when raise_exception then
    if sqlerrm like 'FAIL:%' then raise; end if;
  end;

  update public.vehiculo v set asientos_ocupados = 13 where v.id_vehiculo = vehicle_id;
  begin
    perform public.admin_save_driver_vehicle(target_id, license, plate, 'Micro', 'Prueba', 12, line_id);
    raise exception 'FAIL: redujo capacidad bajo ocupación';
  exception when raise_exception then
    if sqlerrm like 'FAIL:%' then raise; end if;
  end;
  update public.vehiculo v set asientos_ocupados = 0 where v.id_vehiculo = vehicle_id;

  begin
    perform public.admin_save_driver_vehicle(target_id, license, plate, 'Micro', 'Prueba', 12, null);
    raise exception 'FAIL: aceptó línea nula';
  exception when raise_exception then
    if sqlerrm like 'FAIL:%' then raise; end if;
  end;

  perform set_config('request.jwt.claim.sub', target_id::text, true);
  begin
    perform public.admin_save_driver_vehicle(target_id, license, plate, 'Micro', 'Prueba', 12, line_id);
    raise exception 'FAIL: un chofer pudo editar como administrador';
  exception when raise_exception then
    if sqlerrm like 'FAIL:%' then raise; end if;
  end;
  perform set_config('request.jwt.claim.sub', admin_id::text, true);
end $$;
rollback;
select 'OK: RPC admin de chofer valida permisos, datos, ocupación y línea' as resultado;
