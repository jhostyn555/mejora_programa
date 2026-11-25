begin;

do $$
declare
  v_total integer;
  v_duplicados integer;
  v_huerfanos integer;
  v_validos integer;
begin
  select count(*) into v_total from public.ruta_gtfs_linea;
  if v_total = 0 then
    raise exception 'FAIL: no hay mapeo ruta GTFS a línea';
  end if;

  select count(*) into v_duplicados
  from (
    select codigo_ruta
    from public.ruta_gtfs_linea
    group by codigo_ruta
    having count(*) > 1
  ) d;
  if v_duplicados <> 0 then
    raise exception 'FAIL: hay códigos de ruta GTFS duplicados';
  end if;

  select count(*) into v_huerfanos
  from public.ruta_gtfs_linea r
  where not exists (select 1 from public.linea l where l.id_linea = r.id_linea);
  if v_huerfanos <> 0 then
    raise exception 'FAIL: hay mapeos que referencian líneas inexistentes';
  end if;

  select count(*) into v_validos
  from public.ruta_gtfs_linea
  where btrim(codigo_ruta) = ''
     or btrim(codigo_ruta) is null
     or id_linea is null;
  if v_validos <> 0 then
    raise exception 'FAIL: hay mapeos vacíos';
  end if;

  if not exists (select 1 from public.ruta_gtfs_linea where codigo_ruta = '4204592') then
    raise exception 'FAIL: falta el trip_id 4204592';
  end if;
  if not exists (select 1 from public.ruta_gtfs_linea where codigo_ruta = '4247869') then
    raise exception 'FAIL: falta el trip_id 4247869';
  end if;
  if not exists (select 1 from public.ruta_gtfs_linea where codigo_ruta = '4480208') then
    raise exception 'FAIL: falta el trip_id 4480208';
  end if;
  if not exists (select 1 from public.ruta_gtfs_linea where codigo_ruta = '4655384') then
    raise exception 'FAIL: falta el trip_id 4655384';
  end if;

  if not has_table_privilege('anon', 'public.ruta_gtfs_linea', 'select') then
    raise exception 'FAIL: anon no puede consultar ruta_gtfs_linea';
  end if;
  if has_table_privilege('anon', 'public.ruta_gtfs_linea', 'insert') then
    raise exception 'FAIL: anon puede insertar en ruta_gtfs_linea';
  end if;
  if has_table_privilege('authenticated', 'public.ruta_gtfs_linea', 'insert') then
    raise exception 'FAIL: authenticated tiene insert amplio en ruta_gtfs_linea';
  end if;
end $$;

do $$
begin
  raise notice 'OK: mapeo GTFS a línea consistente y legible por el cliente';
end $$;

rollback;
