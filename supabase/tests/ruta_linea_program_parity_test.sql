begin;

do $$
declare
  v_lineas integer;
  v_puntos integer;
begin
  select count(*)
  into v_lineas
  from (
    select l.id_linea
    from public.linea l
    join public.ruta r on r.id_linea = l.id_linea
    where r.nombre_ruta = left(l.nombre_linea || ' - Ruta ida/vuelta', 100)
    group by l.id_linea
  ) d;
  if v_lineas <> 20 then
    raise exception 'FAIL: se esperaban 20 rutas generadas desde el programa, hay %', v_lineas;
  end if;

  select count(*)
  into v_puntos
  from public.ruta_linea rl
  join public.ruta r on r.id_ruta = rl.id_ruta
  join public.linea l on l.id_linea = r.id_linea
  where r.nombre_ruta = left(l.nombre_linea || ' - Ruta ida/vuelta', 100);
  if v_puntos <> 4566 then
    raise exception 'FAIL: las rutas generadas tienen % puntos, esperados 4566', v_puntos;
  end if;

  if exists (
    with prog as (
      select
        id_linea,
        count(*)::int as total,
        md5(string_agg(id_linea::text || '|' || nombre || '|' || round(latitud::numeric, 10)::text || '|' || round(longitud::numeric, 10)::text || '|' || orden::text, E'\n' order by orden)) as hash_ida,
        md5(string_agg(id_linea::text || '|' || nombre || '|' || round(latitud::numeric, 10)::text || '|' || round(longitud::numeric, 10)::text || '|' || orden::text, E'\n' order by orden desc)) as hash_vuelta
      from public.linea_parada
      group by id_linea
    ),
    puntos_ruta as (
      select
        rl.id_linea,
        rl.sentido,
        md5(string_agg(
          rl.id_linea::text || '|' || rl.nombre || '|' || round(rl.latitud::numeric, 10)::text || '|' || round(rl.longitud::numeric, 10)::text || '|' ||
          (case when rl.sentido = 'ida' then rl.orden - 1 else p.total - rl.orden + 2 end)::text,
          E'\n' order by rl.orden
        )) as hash
      from public.ruta_linea rl
      join public.ruta r on r.id_ruta = rl.id_ruta
      join public.linea l on l.id_linea = r.id_linea
      join prog p on p.id_linea = rl.id_linea
      where r.nombre_ruta = left(l.nombre_linea || ' - Ruta ida/vuelta', 100)
        and rl.punto_tipo = 'parada'
      group by rl.id_linea, rl.sentido
    )
    select 1
    from prog p
    join puntos_ruta pr on pr.id_linea = p.id_linea
    where (pr.sentido = 'ida' and pr.hash is distinct from p.hash_ida)
       or (pr.sentido = 'vuelta' and pr.hash is distinct from p.hash_vuelta)
  ) then
    raise exception 'FAIL: las paradas de ruta_linea no coinciden con el programa';
  end if;
end $$;

rollback;

select 'OK: ruta_linea contiene las paradas del programa en ida y vuelta' as resultado;
