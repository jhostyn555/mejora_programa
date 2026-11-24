-- ============================================================================
-- Ubicaciones de origen y destino para las líneas de transporte
-- Ejecutar en el SQL Editor de Supabase (o con `supabase db push`).
--
-- Agrega a public.linea:
--   * origen_nombre / destino_nombre  -> texto legible para el usuario
--   * latitud_origen / longitud_origen
--   * latitud_destino / longitud_destino -> coordenadas GPS (WGS84)
-- ============================================================================

alter table public.linea
  add column if not exists origen_nombre    text,
  add column if not exists destino_nombre   text,
  add column if not exists latitud_origen   double precision,
  add column if not exists longitud_origen  double precision,
  add column if not exists latitud_destino  double precision,
  add column if not exists longitud_destino double precision;

comment on column public.linea.origen_nombre    is 'Nombre legible del punto de partida (ej. Plaza 14 de Septiembre)';
comment on column public.linea.destino_nombre   is 'Nombre legible del punto de llegada (ej. Coronilla)';
comment on column public.linea.latitud_origen   is 'Latitud GPS del origen (WGS84)';
comment on column public.linea.longitud_origen  is 'Longitud GPS del origen (WGS84)';
comment on column public.linea.latitud_destino  is 'Latitud GPS del destino (WGS84)';
comment on column public.linea.longitud_destino is 'Longitud GPS del destino (WGS84)';

-- Refresca el cache de esquema de PostgREST para que las columnas
-- estén disponibles de inmediato en la API REST.
notify pgrst, 'reload schema';
