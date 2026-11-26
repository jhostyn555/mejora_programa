-- Tabla de tarifas de viaje para clientes (editable por el administrador/alcaldía).
-- Ejecutar en el SQL Editor de Supabase.

create table if not exists public.tarifa (
  id_tarifa serial primary key,
  tipo text not null default 'normal',          -- 'normal', 'estudiante', 'tercera_edad', etc.
  monto numeric(10,2) not null default 2.00,    -- monto en bolivianos
  descripcion text,
  activo boolean not null default true,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id)
);

alter table public.tarifa enable row level security;

drop policy if exists "tarifa select active" on public.tarifa;
create policy "tarifa select active"
  on public.tarifa for select to authenticated
  using (activo = true);

drop policy if exists "tarifa write admin" on public.tarifa;
create policy "tarifa write admin"
  on public.tarifa for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

grant select, insert, update, delete on public.tarifa to authenticated;
grant usage, select on sequence public.tarifa_id_tarifa_seq to authenticated;
revoke trigger, references, truncate on public.tarifa from anon, authenticated;

create or replace function public.tg_tarifa_audit()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  new.updated_by := auth.uid();
  return new;
end;
$$;

drop trigger if exists trg_tarifa_audit on public.tarifa;
create trigger trg_tarifa_audit
  before insert or update on public.tarifa
  for each row execute function public.tg_tarifa_audit();

revoke all on function public.tg_tarifa_audit() from public, anon, authenticated;

alter table public.tarifa drop constraint if exists tarifa_monto_no_negativo;
alter table public.tarifa
  add constraint tarifa_monto_no_negativo check (monto >= 0);

-- Tarifa por defecto
insert into public.tarifa (tipo, monto, descripcion, activo)
values ('normal', 2.00, 'Tarifa estándar para clientes', true)
on conflict do nothing;

notify pgrst, 'reload schema';
