-- Tabla para controlar transitos diarios por línea (viajes y clientes)
-- Ejecutar en el SQL Editor de Supabase.

create table if not exists public.linea_dia_transito (
  id_transito serial primary key,
  id_linea integer references public.linea(id_linea) on delete cascade,
  fecha date not null,
  cantidad_viajes integer not null default 0,
  cantidad_clientes integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(id_linea, fecha)
);

alter table public.linea_dia_transito enable row level security;

-- Lectura: cualquiera autenticado puede ver
create policy "linea_dia_transito select"
  on public.linea_dia_transito for select to authenticated
  using (true);

-- Escritura: solo administrador
create policy "linea_dia_transito write admin"
  on public.linea_dia_transito for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

grant select, insert, update, delete on public.linea_dia_transito to authenticated;
grant usage, select on sequence public.linea_dia_transito_id_transito_seq to authenticated;

notify pgrst, 'reload schema';
