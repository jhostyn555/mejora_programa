begin;

insert into public.ruta (id_linea, nombre_ruta, descripcion_trazado, activo)
select
  l.id_linea,
  left(l.nombre_linea || ' - Ruta ida/vuelta', 100),
  'Trazado generado desde paradas GTFS',
  true
from public.linea l
where l.id_linea in (7, 8, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96, 97, 98, 99, 100, 101, 102, 117, 281)
  and not exists (
    select 1
    from public.ruta r
    where r.id_linea = l.id_linea
      and r.nombre_ruta = left(l.nombre_linea || ' - Ruta ida/vuelta', 100)
  );

delete from public.ruta_linea
where id_ruta in (
  select r.id_ruta
  from public.ruta r
  join public.linea l on l.id_linea = r.id_linea
  where l.id_linea in (7, 8, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96, 97, 98, 99, 100, 101, 102, 117, 281)
    and r.nombre_ruta = left(l.nombre_linea || ' - Ruta ida/vuelta', 100)
);

with rutas as (
  select r.id_ruta, r.id_linea
  from public.ruta r
  join public.linea l on l.id_linea = r.id_linea
  where l.id_linea in (7, 8, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96, 97, 98, 99, 100, 101, 102, 117, 281)
    and r.nombre_ruta = left(l.nombre_linea || ' - Ruta ida/vuelta', 100)
),
totales as (
  select id_linea, count(*)::int as total
  from public.linea_parada
  where id_linea in (7, 8, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96, 97, 98, 99, 100, 101, 102, 117, 281)
  group by id_linea
),
puntos as (
  select
    r.id_ruta,
    r.id_linea,
    'ida'::text as sentido,
    1 as orden,
    'origen'::text as punto_tipo,
    l.origen_nombre as nombre,
    l.latitud_origen as latitud,
    l.longitud_origen as longitud
  from rutas r
  join public.linea l on l.id_linea = r.id_linea
  union all
  select
    r.id_ruta,
    r.id_linea,
    'ida'::text,
    p.orden + 1,
    'parada'::text,
    p.nombre,
    p.latitud,
    p.longitud
  from rutas r
  join public.linea_parada p on p.id_linea = r.id_linea
  union all
  select
    r.id_ruta,
    r.id_linea,
    'ida'::text,
    t.total + 2,
    'destino'::text,
    l.destino_nombre,
    l.latitud_destino,
    l.longitud_destino
  from rutas r
  join public.linea l on l.id_linea = r.id_linea
  join totales t on t.id_linea = r.id_linea
  union all
  select
    r.id_ruta,
    r.id_linea,
    'vuelta'::text,
    1,
    'destino'::text,
    l.destino_nombre,
    l.latitud_destino,
    l.longitud_destino
  from rutas r
  join public.linea l on l.id_linea = r.id_linea
  union all
  select
    r.id_ruta,
    r.id_linea,
    'vuelta'::text,
    t.total - p.orden + 2,
    'parada'::text,
    p.nombre,
    p.latitud,
    p.longitud
  from rutas r
  join totales t on t.id_linea = r.id_linea
  join public.linea_parada p on p.id_linea = r.id_linea
  union all
  select
    r.id_ruta,
    r.id_linea,
    'vuelta'::text,
    t.total + 2,
    'origen'::text,
    l.origen_nombre,
    l.latitud_origen,
    l.longitud_origen
  from rutas r
  join public.linea l on l.id_linea = r.id_linea
  join totales t on t.id_linea = r.id_linea
)
insert into public.ruta_linea (
  id_ruta,
  id_linea,
  sentido,
  orden,
  punto_tipo,
  nombre,
  latitud,
  longitud
)
select
  id_ruta,
  id_linea,
  sentido,
  orden,
  punto_tipo,
  nombre,
  latitud,
  longitud
from puntos
order by id_ruta, sentido, orden;

commit;
