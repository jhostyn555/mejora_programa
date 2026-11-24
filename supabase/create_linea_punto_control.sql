-- ============================================================================
-- Puntos de control (checkpoints) por línea de transporte
-- Ejecutar en el SQL Editor de Supabase (o con `supabase db push`).
--
-- Cada línea puede tener uno o más puntos de control que los usuarios con rol
-- control revisan antes de llegar al destino. Se guardan ordenadamente.
-- ============================================================================

create table if not exists public.linea_punto_control (
  id_punto_control serial primary key,
  id_linea integer not null
    references public.linea(id_linea) on delete cascade,
  nombre text not null check (char_length(btrim(nombre)) > 0),
  latitud double precision not null check (latitud between -90 and 90),
  longitud double precision not null check (longitud between -180 and 180),
  orden integer not null default 1 check (orden >= 1),
  constraint linea_punto_control_id_linea_orden_key unique (id_linea, orden)
);

comment on table public.linea_punto_control is
  'Puntos de control (checkpoints) ordenados de una línea de transporte';
comment on column public.linea_punto_control.id_punto_control is 'Identificador del punto de control';
comment on column public.linea_punto_control.id_linea is 'Línea propietaria; ON DELETE CASCADE al eliminar la línea';
comment on column public.linea_punto_control.nombre is 'Nombre legible del punto de control';
comment on column public.linea_punto_control.latitud is 'Latitud GPS del punto (WGS84)';
comment on column public.linea_punto_control.longitud is 'Longitud GPS del punto (WGS84)';
comment on column public.linea_punto_control.orden is 'Posición del punto dentro de la línea (1..N), única por línea';

alter table public.linea_punto_control enable row level security;

drop policy if exists "linea_punto_control select any" on public.linea_punto_control;
create policy "linea_punto_control select any"
  on public.linea_punto_control for select to anon, authenticated
  using (true);

drop policy if exists "linea_punto_control write admin control" on public.linea_punto_control;
drop policy if exists "linea_punto_control write admin" on public.linea_punto_control;
create policy "linea_punto_control write admin"
  on public.linea_punto_control for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

grant select on public.linea_punto_control to anon, authenticated;
grant select, insert, update, delete on public.linea_punto_control to authenticated;
grant usage, select on sequence public.linea_punto_control_id_punto_control_seq to authenticated;

notify pgrst, 'reload schema';
