begin;

do $$
declare
  v_def text;
begin
  select pg_get_constraintdef(oid)
  into v_def
  from pg_constraint
  where conrelid = 'public.vehiculo'::regclass
    and conname = 'vehiculo_id_chofer_fkey';
  if v_def is null or v_def not like '%REFERENCES chofer%' or v_def not like '%ON DELETE RESTRICT%' then
    raise exception 'FAIL: vehiculo no depende de chofer con ON DELETE RESTRICT';
  end if;

  select pg_get_constraintdef(oid)
  into v_def
  from pg_constraint
  where conrelid = 'public.historial_vehiculo_registro'::regclass
    and conname = 'historial_vehiculo_registro_id_vehiculo_fkey';
  if v_def is null or v_def not like '%REFERENCES vehiculo%' or v_def not like '%ON DELETE SET NULL%' then
    raise exception 'FAIL: el historial no depende de vehiculo con ON DELETE SET NULL';
  end if;

  select pg_get_constraintdef(oid)
  into v_def
  from pg_constraint
  where conrelid = 'public.historial_vehiculo_registro'::regclass
    and conname = 'historial_vehiculo_registro_id_chofer_fkey';
  if v_def is null or v_def not like '%REFERENCES chofer%' or v_def not like '%ON DELETE SET NULL%' then
    raise exception 'FAIL: el historial no depende de chofer con ON DELETE SET NULL';
  end if;

  if exists (select 1 from public.vehiculo where id_vehiculo = 3) then
    raise exception 'FAIL: el vehículo sin chofer todavía existe';
  end if;

  if exists (
    select 1
    from public.historial_vehiculo_registro
    where id_vehiculo is not null
      and not exists (
        select 1 from public.vehiculo v where v.id_vehiculo = historial_vehiculo_registro.id_vehiculo
      )
  ) then
    raise exception 'FAIL: hay historial con vehículo inexistente';
  end if;

  if exists (
    select 1
    from public.historial_vehiculo_registro
    where id_chofer is not null
      and not exists (
        select 1 from public.chofer c where c.id_chofer = historial_vehiculo_registro.id_chofer
      )
  ) then
    raise exception 'FAIL: hay historial con chofer inexistente';
  end if;
end $$;

do $$
declare
  v_ok boolean := false;
begin
  begin
    insert into public.vehiculo (placa, id_chofer, id_linea)
    values ('TEST-SC-2147483647', 2147483647, 7);
  exception when foreign_key_violation then
    v_ok := true;
  end;
  if not v_ok then
    raise exception 'FAIL: se aceptó un vehículo con chofer inexistente';
  end if;
end $$;

do $$
declare
  v_ok boolean := false;
begin
  begin
    insert into public.historial_vehiculo_registro (
      id_vehiculo, placa, tipo_vehiculo, tipo_nombre, marca_nombre, modelo_nombre,
      descripcion, asientos_totales, id_chofer, chofer_nombre, id_linea, activo, fecha
    )
    values (
      2147483647, 'TEST-HIST-FK', 'TEST', 'TEST', '', '', '', 1,
      2147483647, 'TEST', 7, true, now()
    );
  exception when foreign_key_violation then
    v_ok := true;
  end;
  if not v_ok then
    raise exception 'FAIL: se aceptó historial con chofer o vehículo inexistente';
  end if;
end $$;

rollback;

select 'OK: vehículo sin chofer eliminado y dependencias de historial activas' as resultado;
