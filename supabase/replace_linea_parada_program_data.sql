begin;

lock table public.linea_parada in exclusive mode;

create temp table tmp_program_parada on commit drop as
select id_linea, nombre, latitud, longitud, orden
from public.linea_parada
where id_linea in (7, 8, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96, 97, 98, 99, 100, 101, 102, 117, 281);

do $$
declare
  v_total integer;
  v_hash text;
begin
  select count(*) into v_total from tmp_program_parada;
  if v_total <> 2243 then
    raise exception 'FAIL: el programa debe tener 2243 paradas, tiene %', v_total;
  end if;

  select md5(string_agg(id_linea::text || '|' || nombre || '|' || round(latitud::numeric, 10)::text || '|' || round(longitud::numeric, 10)::text || '|' || orden::text, E'\n' order by id_linea, orden))
  into v_hash
  from tmp_program_parada;
  if v_hash <> '4e1f6ca65bd1a677020b38ac6c7cb389' then
    raise exception 'FAIL: las paradas actuales no coinciden con el programa';
  end if;

  if exists (
    select 1
    from tmp_program_parada p
    where not exists (select 1 from public.linea l where l.id_linea = p.id_linea)
  ) then
    raise exception 'FAIL: el programa contiene una línea inexistente';
  end if;

  if exists (
    select 1
    from (
      select id_linea, count(*) as total
      from tmp_program_parada
      group by id_linea, orden
      having count(*) > 1
    ) d
  ) then
    raise exception 'FAIL: el programa contiene órdenes duplicados';
  end if;

  if exists (
    select 1
    from (
      select id_linea, min(orden) as min_orden, max(orden) as max_orden, count(*) as total
      from tmp_program_parada
      group by id_linea
    ) d
    where min_orden <> 1 or max_orden <> total
  ) then
    raise exception 'FAIL: el programa tiene órdenes no consecutivos';
  end if;
end $$;

delete from public.linea_parada
where id_linea in (7, 8, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96, 97, 98, 99, 100, 101, 102, 117, 281, 682, 683, 684);

insert into public.linea_parada (id_linea, nombre, latitud, longitud, orden)
select id_linea, nombre, latitud, longitud, orden
from tmp_program_parada
order by id_linea, orden;

do $$
declare
  v_total integer;
  v_hash text;
begin
  select count(*) into v_total from public.linea_parada;
  if v_total <> 2243 then
    raise exception 'FAIL: después del reemplazo hay % paradas, esperadas 2243', v_total;
  end if;

  select md5(string_agg(id_linea::text || '|' || nombre || '|' || round(latitud::numeric, 10)::text || '|' || round(longitud::numeric, 10)::text || '|' || orden::text, E'\n' order by id_linea, orden))
  into v_hash
  from public.linea_parada;
  if v_hash <> '4e1f6ca65bd1a677020b38ac6c7cb389' then
    raise exception 'FAIL: el reemplazo no conservó las paradas del programa';
  end if;
end $$;

commit;
