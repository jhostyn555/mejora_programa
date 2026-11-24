begin;

alter table public.ruta_linea
  drop constraint if exists ruta_linea_punto_tipo_check;

alter table public.ruta_linea
  add constraint ruta_linea_punto_tipo_check
  check (punto_tipo in ('origen', 'parada', 'destino', 'control'));

notify pgrst, 'reload schema';

commit;
