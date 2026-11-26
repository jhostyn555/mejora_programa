-- Registro de la línea que el cliente va a tomar y de sus pagos.
-- Aplicar en el SQL Editor de Supabase después de chofer_control_migration.sql.

create table if not exists public.cliente_linea_registro (
  id_registro bigint generated always as identity primary key,
  id_cliente integer not null references public.cliente (id_cliente) on delete cascade,
  id_linea integer not null references public.linea (id_linea) on delete cascade,
  fecha_hora timestamptz not null default now()
);

create table if not exists public.cliente_pago (
  id_pago bigint generated always as identity primary key,
  id_cliente integer not null references public.cliente (id_cliente) on delete cascade,
  id_linea integer not null references public.linea (id_linea) on delete cascade,
  id_vehiculo integer references public.vehiculo (id_vehiculo) on delete set null,
  metodo text not null check (metodo in ('qr', 'tarjeta')),
  monto numeric(10, 2) not null default 0,
  fecha_hora timestamptz not null default now()
);

create index if not exists idx_cliente_linea_registro_cliente
  on public.cliente_linea_registro (id_cliente, fecha_hora desc);
create index if not exists idx_cliente_pago_cliente
  on public.cliente_pago (id_cliente, fecha_hora desc);

alter table public.cliente_linea_registro enable row level security;
alter table public.cliente_pago enable row level security;

grant select, insert on public.cliente_linea_registro to authenticated;
grant select, insert on public.cliente_pago to authenticated;

drop policy if exists "cliente lee sus registros de linea" on public.cliente_linea_registro;
create policy "cliente lee sus registros de linea"
  on public.cliente_linea_registro for select to authenticated
  using (id_cliente = public.my_cliente_id() or public.is_admin() or public.is_control());

drop policy if exists "cliente registra su linea" on public.cliente_linea_registro;
create policy "cliente registra su linea"
  on public.cliente_linea_registro for insert to authenticated
  with check (id_cliente = public.my_cliente_id());

drop policy if exists "cliente lee sus pagos" on public.cliente_pago;
create policy "cliente lee sus pagos"
  on public.cliente_pago for select to authenticated
  using (id_cliente = public.my_cliente_id() or public.is_admin() or public.is_control());

drop policy if exists "cliente registra sus pagos" on public.cliente_pago;
create policy "cliente registra sus pagos"
  on public.cliente_pago for insert to authenticated
  with check (id_cliente = public.my_cliente_id());
