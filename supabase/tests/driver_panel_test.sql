-- Comprobación de integración: todos los cambios de datos se revierten.
begin;
do $$
declare uid uuid;
begin
  select p.id into uid from public.profiles p
    join public.persona pe on pe.id_usuario = p.id
    join public.chofer c on c.id_persona = pe.id_persona
    where p.role = 'chofer' limit 1;
  if uid is null then raise exception 'Se necesita una cuenta chofer para la prueba'; end if;
  perform set_config('request.jwt.claim.sub', uid::text, true);
  perform set_config('test.driver_uid', uid::text, true);
  if has_function_privilege('anon', 'public.save_driver_vehicle(text,text,text,text,integer,integer)', 'execute') then
    raise exception 'anon puede registrar vehículos';
  end if;
end $$;
set local role authenticated;
do $$
declare line_id integer; before_count integer; after_count integer; vehicle_id integer;
begin
  select id_linea into line_id from public.linea where activo limit 1;
  perform public.save_driver_vehicle('TEST-LICENSE-' || txid_current(), 'TEST-' || txid_current(), 'Trufi', 'Vehículo de prueba', 100, line_id);
  select id_vehiculo into vehicle_id from public.vehiculo where id_chofer = public.my_chofer_id() order by id_vehiculo limit 1;
  select count(*) into before_count from public.vehiculo where id_chofer = public.my_chofer_id();
  update public.vehiculo set asientos_ocupados = 0 where id_vehiculo = vehicle_id;
  perform public.save_driver_vehicle('TEST-LICENSE-' || txid_current(), 'TEST-' || txid_current(), 'Coaster', 'Vehículo de prueba editado', 2, line_id);
  select count(*) into after_count from public.vehiculo where id_chofer = public.my_chofer_id();
  if before_count <> after_count then raise exception 'Guardar duplicó el vehículo'; end if;
  begin
    perform public.change_driver_seats(-1);
    raise exception 'FAIL: aceptó ocupación negativa';
  exception when raise_exception then
    if sqlerrm like 'FAIL:%' then raise; end if;
  end;
  perform public.change_driver_seats(1);
  perform public.change_driver_seats(1);
  begin
    perform public.change_driver_seats(1);
    raise exception 'FAIL: aceptó sobrecupo';
  exception when raise_exception then
    if sqlerrm like 'FAIL:%' then raise; end if;
  end;
  if (select asientos_ocupados from public.vehiculo where id_vehiculo = vehicle_id) <> 2 then
    raise exception 'El contador no se conservó';
  end if;
  begin
    perform public.save_driver_vehicle('TEST-LICENSE-' || txid_current(), 'TEST-' || txid_current(), 'Micro', 'Prueba', 1, line_id);
    raise exception 'FAIL: redujo capacidad bajo ocupación';
  exception when raise_exception then
    if sqlerrm like 'FAIL:%' then raise; end if;
  end;
  begin
    update public.vehiculo set id_chofer = null where id_vehiculo = vehicle_id;
    raise exception 'FAIL: permitió quitar el propietario';
  exception when insufficient_privilege then null;
  end;
  perform set_config('request.jwt.claim.sub', '', true);
  begin
    perform public.change_driver_seats(1);
    raise exception 'FAIL: aceptó una sesión sin usuario';
  exception when raise_exception then
    if sqlerrm like 'FAIL:%' then raise; end if;
  end;
end $$;
rollback;
select 'OK: registro, edición, ocupación, capacidad, propietario y sesión' as resultado;
