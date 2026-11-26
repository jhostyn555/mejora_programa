begin;

do $$
declare
  v_total integer;
  v_hash text;
begin
  select count(*) into v_total from public.linea_parada;
  if v_total <> 2243 then
    raise exception 'FAIL: hay % paradas, esperadas 2243 del programa', v_total;
  end if;

  select md5(string_agg(id_linea::text || '|' || nombre || '|' || round(latitud::numeric, 10)::text || '|' || round(longitud::numeric, 10)::text || '|' || orden::text, E'\n' order by id_linea, orden))
  into v_hash
  from public.linea_parada;
  if v_hash <> '4e1f6ca65bd1a677020b38ac6c7cb389' then
    raise exception 'FAIL: las paradas no coinciden con el programa';
  end if;

  if exists (
    select 1 from public.linea_parada where id_linea in (682, 683, 684)
  ) then
    raise exception 'FAIL: las líneas sin paradas del programa tienen paradas en supabase';
  end if;

  if exists (
    select 1
    from (
      select id_linea, min(orden) as min_orden, max(orden) as max_orden, count(*) as total
      from public.linea_parada
      group by id_linea
    ) d
    where min_orden <> 1 or max_orden <> total
  ) then
    raise exception 'FAIL: los órdenes de paradas no son consecutivos';
  end if;
end $$;

rollback;

select 'OK: paradas de supabase reemplazadas por las del programa' as resultado;
