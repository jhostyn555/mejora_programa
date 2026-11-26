begin;

insert into public.linea (
  nombre_linea,
  descripcion,
  origen_nombre,
  destino_nombre,
  latitud_origen,
  longitud_origen,
  latitud_destino,
  longitud_destino
)
values
  (
    'MicroBus B - Pasaje F',
    'Asociación: Sindicato de colectiveros y microbuses radio urbano y suburbano ciudad de Cochabamba',
    'Calle Las Buganvillas',
    'Avenida Melchor Pérez de Olguín y Rotonda Melchor Pérez de Olguín e Ingavi',
    -17.3628652,
    -66.1395031,
    -17.401334,
    -66.1829146
  ),
  (
    'Trufi 106 - Avenida Ayacucho',
    'Asociación: Asociación de transporte integrado de servicio público Apote',
    'Avenida Cochabamba',
    'Calle Ismael Montes',
    -17.3377786,
    -66.2651124,
    -17.4009738,
    -66.1573928
  ),
  (
    'Trufi 290 - Chilimarca',
    'Asociación: Sindicato mixto de trufibuses Vinto',
    'Avenida Albina Patiño',
    'Chilimarca',
    -17.3942675,
    -66.2804969,
    -17.3329246,
    -66.1977751
  )
on conflict (nombre_linea) do nothing;

insert into public.ruta_gtfs_linea (codigo_ruta, id_linea)
select m.codigo_ruta, l.id_linea
from (
  values
    ('4204592', 'MiniBus 270 - Avenida Blanco Galindo (Avenida Pantaleón%'),
    ('4247869', 'MicroBus B - Pasaje F'),
    ('4480208', 'Trufi 106 - Avenida Ayacucho'),
    ('4655384', 'Trufi 290 - Chilimarca')
) as m (codigo_ruta, patron_nombre)
join public.linea l
  on l.nombre_linea like m.patron_nombre
on conflict (codigo_ruta) do update
  set id_linea = excluded.id_linea;

commit;
