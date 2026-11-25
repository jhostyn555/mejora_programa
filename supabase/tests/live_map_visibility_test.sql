begin;

do $$
declare
  v_admin uuid;
  v_chofer_uid uuid;
  v_control_uid uuid;
  v_linea1 integer;
  v_linea2 integer;
  v_linea_control integer;
  v_chofer integer;
  v_visible integer;
  v_control_point integer;
begin
  select id into v_admin from public.profiles where role = 'admin' limit 1;
  select p.id, c.id_chofer into v_chofer_uid, v_chofer
    from public.profiles p
    join public.persona pe on pe.id_usuario = p.id
    join public.chofer c on c.id_persona = pe.id_persona and c.activo
   where p.role = 'chofer' limit 1;
  select p.id, c.id_linea into v_control_uid, v_linea_control
    from public.profiles p
    join public.persona pe on pe.id_usuario = p.id
    join public.control c on c.id_persona = pe.id_persona and c.activo
   where p.role = 'control' limit 1;
  select id_linea into v_linea1 from public.linea order by id_linea limit 1;
  select id_linea into v_linea2 from public.linea order by id_linea limit 1 offset 1;

  if v_admin is null or v_chofer_uid is null or v_chofer is null
     or v_control_uid is null or v_linea1 is null or v_linea2 is null
     or v_linea_control is null then
    raise exception 'FAIL: faltan datos base para la prueba de mapa en vivo';
  end if;

  perform set_config('test.lm.admin', v_admin::text, true);
  perform set_config('test.lm.chofer_uid', v_chofer_uid::text, true);
  perform set_config('test.lm.control_uid', v_control_uid::text, true);
  perform set_config('test.lm.linea1', v_linea1::text, true);
  perform set_config('test.lm.linea2', v_linea2::text, true);
  perform set_config('test.lm.chofer', v_chofer::text, true);

  if has_function_privilege('anon', 'public.set_linea_mapa_visibilidad(integer,boolean)', 'execute')
     or has_function_privilege('anon', 'public.stop_vehicle_tracking()', 'execute') then
    raise exception 'FAIL: anon puede ejecutar RPCs de mapa en vivo';
  end if;
  if not has_function_privilege('authenticated', 'public.set_linea_mapa_visibilidad(integer,boolean)', 'execute')
     or not has_function_privilege('authenticated', 'public.stop_vehicle_tracking()', 'execute') then
    raise exception 'FAIL: authenticated no puede ejecutar RPCs de mapa en vivo';
  end if;

  insert into public.linea_mapa_visibilidad (id_linea, visible_en_cliente)
  values (v_linea1, true), (v_linea2, false)
  on conflict (id_linea) do update
    set visible_en_cliente = excluded.visible_en_cliente, updated_at = now();

  insert into public.vehiculo (placa, latitud, longitud, id_chofer, id_linea, activo, ubicacion_activa, updated_at)
  values ('TESTLM-V-' || substr(md5(now()::text), 1, 6), -17.4, -66.2, v_chofer, v_linea1, true, true, now())
  returning id_vehiculo into v_visible;

  insert into public.vehiculo (placa, latitud, longitud, id_chofer, id_linea, activo, ubicacion_activa, updated_at)
  values ('TESTLM-X-' || substr(md5(now()::text), 1, 6), -17.4, -66.2, v_chofer, v_linea2, true, true, now());
  insert into public.vehiculo (placa, latitud, longitud, id_chofer, id_linea, activo, ubicacion_activa, updated_at)
  values ('TESTLM-S-' || substr(md5(now()::text), 1, 6), -17.4, -66.2, v_chofer, v_linea1, true, true, now() - interval '3 minutes');
  insert into public.vehiculo (placa, latitud, longitud, id_chofer, id_linea, activo, ubicacion_activa, updated_at)
  values ('TESTLM-I-' || substr(md5(now()::text), 1, 6), -17.4, -66.2, v_chofer, v_linea1, false, true, now());
  insert into public.vehiculo (placa, latitud, longitud, id_chofer, id_linea, activo, ubicacion_activa, updated_at)
  values ('TESTLM-N-' || substr(md5(now()::text), 1, 6), -17.4, -66.2, v_chofer, v_linea1, true, false, now());

  insert into public.linea_punto_control (id_linea, nombre, latitud, longitud, orden)
  values (v_linea1, 'TEST punto visible', -17.41, -66.21, 900001);
  insert into public.linea_punto_control (id_linea, nombre, latitud, longitud, orden)
  values (v_linea2, 'TEST punto oculto', -17.42, -66.22, 900002);
  insert into public.linea_punto_control (id_linea, nombre, latitud, longitud, orden)
  values (v_linea_control, 'TEST punto control', -17.43, -66.23, 900003)
  returning id_punto_control into v_control_point;

  perform set_config('test.lm.vehiculo_visible', v_visible::text, true);
  perform set_config('test.lm.punto_control', v_control_point::text, true);
end $$;

set local role anon;

do $$
declare
  v_visible integer := current_setting('test.lm.vehiculo_visible')::integer;
  v_count integer;
begin
  if has_table_privilege('anon', 'public.vehiculo', 'select') then
    raise exception 'FAIL: anon tiene select amplio sobre vehiculo';
  end if;
  if has_column_privilege('anon', 'public.vehiculo', 'placa', 'select')
     or has_column_privilege('anon', 'public.vehiculo', 'id_chofer', 'select')
     or has_column_privilege('anon', 'public.vehiculo', 'asientos_totales', 'select') then
    raise exception 'FAIL: anon puede leer columnas sensibles';
  end if;

  select count(*) into v_count from public.vehiculo_live where id_vehiculo = v_visible;
  if v_count <> 1 then
    raise exception 'FAIL: anon no ve el vehículo vivo, fresco y visible';
  end if;

  select count(*) into v_count
    from public.vehiculo_live
   where id_vehiculo <> v_visible
     and updated_at >= now() - interval '2 minutes'
     and ubicacion_activa
     and activo;
  if v_count <> 0 then
    raise exception 'FAIL: anon ve vehículos no visibles o sin tracking';
  end if;

  select count(*) into v_count from public.linea_punto_control where nombre = 'TEST punto visible';
  if v_count <> 1 then
    raise exception 'FAIL: anon no ve punto de control de línea visible';
  end if;
  select count(*) into v_count from public.linea_punto_control where nombre = 'TEST punto oculto';
  if v_count <> 0 then
    raise exception 'FAIL: anon ve punto de control de línea oculta';
  end if;
  select count(*) into v_count from public.linea_mapa_visibilidad where visible_en_cliente = false;
  if v_count <> 0 then
    raise exception 'FAIL: anon ve líneas ocultas';
  end if;
end $$;

reset role;
set local role authenticated;

do $$
declare
  v_admin uuid := current_setting('test.lm.admin')::uuid;
  v_chofer_uid uuid := current_setting('test.lm.chofer_uid')::uuid;
  v_control_uid uuid := current_setting('test.lm.control_uid')::uuid;
  v_linea1 integer := current_setting('test.lm.linea1')::integer;
  v_linea2 integer := current_setting('test.lm.linea2')::integer;
  v_punto_control integer := current_setting('test.lm.punto_control')::integer;
  v_activo_antes boolean;
  v_ok boolean;
  v_count integer;
  v_rows integer;
begin
  perform set_config('request.jwt.claim.sub', v_admin::text, true);
  select activo into v_activo_antes from public.linea where id_linea = v_linea2;
  perform public.set_linea_mapa_visibilidad(v_linea2, true);
  if not (select visible_en_cliente from public.linea_mapa_visibilidad where id_linea = v_linea2) then
    raise exception 'FAIL: set_linea_mapa_visibilidad no activó la visibilidad';
  end if;
  if (select activo from public.linea where id_linea = v_linea2) is distinct from v_activo_antes then
    raise exception 'FAIL: el toggle cambió linea.activo';
  end if;
  perform public.set_linea_mapa_visibilidad(v_linea2, false);

  perform set_config('request.jwt.claim.sub', v_chofer_uid::text, true);
  v_ok := false;
  begin
    perform public.set_linea_mapa_visibilidad(v_linea1, false);
  exception when others then
    v_ok := sqlerrm like '%administrador%';
  end;
  if not v_ok then
    raise exception 'FAIL: un chofer pudo cambiar visibilidad del mapa';
  end if;

  v_ok := false;
  begin
    perform public.upsert_vehicle_location(91, 181);
  exception when others then
    v_ok := sqlerrm like '%latitud%' or sqlerrm like '%longitud%';
  end;
  if not v_ok then
    raise exception 'FAIL: upsert_vehicle_location aceptó coordenadas inválidas';
  end if;

  perform public.upsert_vehicle_location(-17.5, -66.3);
  if not exists (
    select 1 from public.vehiculo
    where id_chofer = current_setting('test.lm.chofer')::integer
      and ubicacion_activa
      and latitud = -17.5
      and longitud = -66.3
  ) then
    raise exception 'FAIL: upsert_vehicle_location no marcó ubicación activa';
  end if;

  perform set_config('request.jwt.claim.sub', v_control_uid::text, true);
  select count(*) into v_count from public.active_vehicles();
  if v_count <> 3 then
    raise exception 'FAIL: active_vehicles no filtra ubicación fresca y activa';
  end if;
  select count(*) into v_count from public.linea_punto_control where id_punto_control = v_punto_control;
  if v_count <> 1 then
    raise exception 'FAIL: control no ve puntos de su línea';
  end if;

  update public.linea_punto_control set nombre = 'TEST mutate' where id_punto_control = v_punto_control;
  get diagnostics v_rows = row_count;
  if v_rows <> 0 then
    raise exception 'FAIL: control pudo escribir puntos de control';
  end if;

  perform set_config('request.jwt.claim.sub', v_chofer_uid::text, true);
  perform public.stop_vehicle_tracking();
  if exists (
    select 1 from public.vehiculo v
    where v.id_chofer = current_setting('test.lm.chofer')::integer
      and v.activo
      and v.ubicacion_activa
      and v.id_vehiculo = (
        select max(v2.id_vehiculo) from public.vehiculo v2
        where v2.id_chofer = v.id_chofer and v2.activo
      )
  ) then
    raise exception 'FAIL: stop_vehicle_tracking no desactivó la ubicación';
  end if;
end $$;

reset role;

do $$
begin
  if (select count(distinct tablename) from pg_publication_tables
      where pubname = 'supabase_realtime' and schemaname = 'public'
        and tablename in ('vehiculo_live', 'linea_punto_control', 'linea_mapa_visibilidad')) <> 3 then
    raise exception 'FAIL: faltan tablas en supabase_realtime';
  end if;
  if exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'vehiculo'
  ) then
    raise exception 'FAIL: vehiculo con datos sensibles está en supabase_realtime';
  end if;
  raise notice 'OK: mapa en vivo respeta visibilidad, frescura, RLS y Realtime';
end $$;

rollback;
