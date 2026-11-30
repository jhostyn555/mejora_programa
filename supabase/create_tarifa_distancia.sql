-- Configuración de tarifas por distancia (global por tipo y por línea).
-- Ejecutar en el SQL Editor de Supabase.

alter table public.tarifa
  add column if not exists por_distancia boolean not null default false,
  add column if not exists modo_distancia text,
  add column if not exists precio_por_km numeric(10,2),
  add column if not exists precio_ida numeric(10,2),
  add column if not exists precio_vuelta numeric(10,2);

alter table public.tarifa drop constraint if exists tarifa_modo_distancia_check;
alter table public.tarifa
  add constraint tarifa_modo_distancia_check
  check (
    modo_distancia is null
    or modo_distancia in ('base_por_km', 'precios_direccion')
  );

alter table public.tarifa drop constraint if exists tarifa_precios_distancia_check;
alter table public.tarifa
  add constraint tarifa_precios_distancia_check
  check (
    (precio_por_km is null or precio_por_km >= 0)
    and (precio_ida is null or precio_ida >= 0)
    and (precio_vuelta is null or precio_vuelta >= 0)
  );

create table if not exists public.tarifa_linea_distancia (
  id_linea integer primary key
    references public.linea(id_linea) on delete cascade,
  por_distancia boolean not null default false,
  modo_distancia text,
  precio_por_km numeric(10,2),
  precio_ida numeric(10,2),
  precio_vuelta numeric(10,2),
  latitud_origen double precision,
  longitud_origen double precision,
  latitud_destino double precision,
  longitud_destino double precision,
  distancia_ida_km numeric(10,2),
  distancia_vuelta_km numeric(10,2),
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id),
  constraint tarifa_linea_distancia_modo_check check (
    modo_distancia is null
    or modo_distancia in ('base_por_km', 'precios_direccion')
  ),
  constraint tarifa_linea_distancia_precios_check check (
    (precio_por_km is null or precio_por_km >= 0)
    and (precio_ida is null or precio_ida >= 0)
    and (precio_vuelta is null or precio_vuelta >= 0)
  ),
  constraint tarifa_linea_distancia_coords_check check (
    (latitud_origen is null or (latitud_origen between -90 and 90))
    and (longitud_origen is null or (longitud_origen between -180 and 180))
    and (latitud_destino is null or (latitud_destino between -90 and 90))
    and (longitud_destino is null or (longitud_destino between -180 and 180))
  ),
  constraint tarifa_linea_distancia_distancias_check check (
    (distancia_ida_km is null or distancia_ida_km >= 0)
    and (distancia_vuelta_km is null or distancia_vuelta_km >= 0)
  )
);

create index if not exists tarifa_linea_distancia_updated_by_idx
  on public.tarifa_linea_distancia (updated_by);

alter table public.tarifa_linea_distancia enable row level security;

revoke all on public.tarifa_linea_distancia from anon, authenticated;
grant select, insert, update, delete on public.tarifa_linea_distancia to authenticated;

drop policy if exists "tarifa_linea_distancia_select_authenticated"
  on public.tarifa_linea_distancia;
create policy "tarifa_linea_distancia_select_authenticated"
  on public.tarifa_linea_distancia
  for select
  to authenticated
  using (true);

drop policy if exists "tarifa_linea_distancia_insert_admin"
  on public.tarifa_linea_distancia;
create policy "tarifa_linea_distancia_insert_admin"
  on public.tarifa_linea_distancia
  for insert
  to authenticated
  with check ((select public.is_admin()));

drop policy if exists "tarifa_linea_distancia_update_admin"
  on public.tarifa_linea_distancia;
create policy "tarifa_linea_distancia_update_admin"
  on public.tarifa_linea_distancia
  for update
  to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));

drop policy if exists "tarifa_linea_distancia_delete_admin"
  on public.tarifa_linea_distancia;
create policy "tarifa_linea_distancia_delete_admin"
  on public.tarifa_linea_distancia
  for delete
  to authenticated
  using ((select public.is_admin()));

create or replace function public.tg_tarifa_linea_distancia_audit()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  new.updated_at := now();
  new.updated_by := auth.uid();
  return new;
end;
$$;

revoke all on function public.tg_tarifa_linea_distancia_audit() from public, anon, authenticated;

drop trigger if exists trg_tarifa_linea_distancia_audit
  on public.tarifa_linea_distancia;
create trigger trg_tarifa_linea_distancia_audit
  before insert or update on public.tarifa_linea_distancia
  for each row execute function public.tg_tarifa_linea_distancia_audit();

notify pgrst, 'reload schema';
