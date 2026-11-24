-- ============================================================================
-- Paradas obligatorias por línea de transporte
-- Ejecutar en el SQL Editor de Supabase (o con `supabase db push`).
--
-- Cada línea registra sus paradas intermedias, excluyendo el origen y el
-- destino (que ya viven en public.linea). Se guardan ordenadamente.
-- ============================================================================

create table if not exists public.linea_parada (
  id_parada serial primary key,
  id_linea integer not null
    references public.linea(id_linea) on delete cascade,
  nombre text not null check (char_length(btrim(nombre)) > 0),
  latitud double precision not null check (latitud between -90 and 90),
  longitud double precision not null check (longitud between -180 and 180),
  orden integer not null default 1 check (orden >= 1),
  constraint linea_parada_id_linea_orden_key unique (id_linea, orden)
);

comment on table public.linea_parada is
  'Paradas intermedias ordenadas de una línea de transporte (sin origen ni destino)';
comment on column public.linea_parada.id_parada is 'Identificador de la parada';
comment on column public.linea_parada.id_linea is 'Línea propietaria; ON DELETE CASCADE al eliminar la línea';
comment on column public.linea_parada.nombre is 'Nombre legible de la parada';
comment on column public.linea_parada.latitud is 'Latitud GPS de la parada (WGS84)';
comment on column public.linea_parada.longitud is 'Longitud GPS de la parada (WGS84)';
comment on column public.linea_parada.orden is 'Posición de la parada dentro de la línea (1..N), única por línea';

alter table public.linea_parada enable row level security;

drop policy if exists "linea_parada select any" on public.linea_parada;
create policy "linea_parada select any"
  on public.linea_parada for select to anon, authenticated
  using (true);

drop policy if exists "linea_parada write admin" on public.linea_parada;
create policy "linea_parada write admin"
  on public.linea_parada for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

grant select on public.linea_parada to anon, authenticated;
grant select, insert, update, delete on public.linea_parada to authenticated;
grant usage, select on sequence public.linea_parada_id_parada_seq to authenticated;

notify pgrst, 'reload schema';
