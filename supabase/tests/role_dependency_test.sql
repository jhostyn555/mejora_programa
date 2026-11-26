-- =============================================================================
-- role_dependency_test.sql
-- Verifica que un cambio de rol deja un único registro vigente, desactiva el
-- anterior (sin borrarlo) y que create_aviso funciona para admin y control.
--
-- Se ejecuta dentro de una transacción y termina con rollback: no deja datos.
--
-- Ejecutar en: Supabase Dashboard -> SQL Editor (o psql -f).
-- =============================================================================

begin;

do $test$
declare
  v_admin uuid;
  v_target uuid;
  v_linea1 integer;
  v_linea2 integer;
  v_persona integer;
  v_persona_original text;
  v_control integer;
  v_chofer integer;
  v_activos integer;
  v_linea_actual integer;
  v_rol text;
  v_aviso integer;
  v_titulo text;
  v_id_control integer;
begin
  select id into v_admin
  from public.profiles
  where role = 'admin'
  order by id
  limit 1;

  select id into v_target
  from public.profiles
  where role = 'cliente'
  order by id
  limit 1;

  if v_admin is null or v_target is null then
    raise exception 'FAIL: faltan datos base (admin/cliente)';
  end if;

  select id_linea into v_linea1
  from public.linea where activo order by id_linea limit 1;
  select id_linea into v_linea2
  from public.linea where activo order by id_linea offset 1 limit 1;

  if v_linea1 is null then
    insert into public.linea (nombre_linea, activo)
    values ('TEST-ROL-A-' || txid_current(), true)
    returning id_linea into v_linea1;
  end if;
  if v_linea2 is null then
    insert into public.linea (nombre_linea, activo)
    values ('TEST-ROL-B-' || txid_current(), true)
    returning id_linea into v_linea2;
  end if;

  select pe.id_persona into v_persona
  from public.persona pe
  where pe.id_usuario = v_target
  order by pe.id_persona
  limit 1;

  if v_persona is null then
    raise exception 'FAIL: el usuario de prueba no tiene persona';
  end if;

  perform set_config('request.jwt.claim.sub', v_admin::text, true);

  -- 1. cliente -> control ------------------------------------------------
  perform public.admin_set_role_with_line(v_target, 'control', v_linea1);

  select role::text into v_rol from public.profiles where id = v_target;
  if v_rol is distinct from 'control' then
    raise exception 'FAIL: el perfil no quedó como control (%)', v_rol;
  end if;

  select count(*) into v_activos
  from public.control c
  where c.id_persona = v_persona and c.activo;
  if v_activos <> 1 then
    raise exception 'FAIL: se esperaba 1 control activo, hay %', v_activos;
  end if;

  select c.id_control, c.id_linea into v_control, v_linea_actual
  from public.control c
  where c.id_persona = v_persona and c.activo;
  if v_linea_actual is distinct from v_linea1 then
    raise exception 'FAIL: el control no quedó en la línea elegida';
  end if;

  if exists (
    select 1 from public.cliente c
    where c.id_persona = v_persona and c.activo
  ) then
    raise exception 'FAIL: quedó un cliente activo con rol control (dato fantasma)';
  end if;

  -- 2. control -> chofer ------------------------------------------------
  perform public.admin_set_role_with_line(v_target, 'chofer', v_linea2);

  select count(*) into v_activos
  from public.control c
  where c.id_persona = v_persona and c.activo;
  if v_activos <> 0 then
    raise exception 'FAIL: quedó un control activo con rol chofer';
  end if;

  if not exists (
    select 1 from public.control c
    where c.id_control = v_control and c.activo = false and c.id_linea is null
  ) then
    raise exception 'FAIL: el control anterior se borró o no se desactivó';
  end if;

  select c.id_chofer into v_chofer
  from public.chofer c
  where c.id_persona = v_persona and c.activo
  order by c.id_chofer
  limit 1;

  if v_chofer is null then
    raise exception 'FAIL: no se creó el chofer';
  end if;

  select count(*) into v_activos
  from public.vehiculo v
  where v.id_chofer = v_chofer and v.activo;
  if v_activos <> 1 then
    raise exception 'FAIL: el chofer debe tener 1 vehículo activo, tiene %', v_activos;
  end if;

  select v.id_linea into v_linea_actual
  from public.vehiculo v
  where v.id_chofer = v_chofer and v.activo;
  if v_linea_actual is distinct from v_linea2 then
    raise exception 'FAIL: el vehículo no quedó en la línea elegida';
  end if;

  if exists (
    select 1 from public.cliente c
    where c.id_persona = v_persona and c.activo
  ) then
    raise exception 'FAIL: quedó un cliente activo con rol chofer (dato fantasma)';
  end if;

  -- 3. chofer -> cliente ------------------------------------------------
  perform public.admin_set_role_with_line(v_target, 'cliente', null);

  select count(*) into v_activos
  from public.cliente c
  where c.id_persona = v_persona and c.activo;
  if v_activos <> 1 then
    raise exception 'FAIL: se esperaba 1 cliente activo, hay %', v_activos;
  end if;

  if not exists (
    select 1 from public.chofer c
    where c.id_chofer = v_chofer and c.activo = false
  ) then
    raise exception 'FAIL: el chofer anterior se borró o no se desactivó';
  end if;

  select count(*) into v_activos
  from public.vehiculo v
  where v.id_chofer = v_chofer and v.activo;
  if v_activos <> 0 then
    raise exception 'FAIL: quedó un vehículo activo de un chofer inactivo';
  end if;

  select count(*) into v_activos
  from public.chofer c
  where c.id_persona = v_persona;
  if v_activos < 1 then
    raise exception 'FAIL: se perdió el historial del chofer';
  end if;

  -- 4. Aviso general del administrador --------------------------------
  v_aviso := public.create_aviso(
    'Aviso general de prueba',
    'Mensaje de prueba del administrador',
    null,
    null
  );

  select a.titulo, a.id_control into v_titulo, v_id_control
  from public.aviso a
  where a.id_aviso = v_aviso;

  if v_titulo is distinct from 'Aviso general de prueba' then
    raise exception 'FAIL: el título del aviso no se guardó (%)', v_titulo;
  end if;
  if v_id_control is not null then
    raise exception 'FAIL: el aviso general del admin no debe tener control';
  end if;

  -- 5. Aviso de un control ---------------------------------------------
  perform public.admin_set_role_with_line(v_target, 'control', v_linea1);

  select c.id_control into v_control
  from public.control c
  where c.id_persona = v_persona and c.activo;

  perform set_config('request.jwt.claim.sub', v_target::text, true);

  v_aviso := public.create_aviso('Aviso del control', 'Mensaje del control');

  select a.titulo, a.id_control into v_titulo, v_id_control
  from public.aviso a
  where a.id_aviso = v_aviso;

  if v_titulo is distinct from 'Aviso del control' then
    raise exception 'FAIL: el título del aviso del control no se guardó';
  end if;
  if v_id_control is distinct from v_control then
    raise exception 'FAIL: el aviso del control no quedó asociado a su control';
  end if;

  raise notice 'OK: dependencia de roles y avisos con título verificados';
end;
$test$;

rollback;
