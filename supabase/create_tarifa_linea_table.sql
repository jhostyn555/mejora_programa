create table if not exists public.tarifa_linea (
  id_linea integer not null
    references public.linea(id_linea) on delete cascade,
  tipo text not null,
  monto numeric(10, 2) not null check (monto >= 0),
  descripcion text,
  activo boolean not null default true,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id),
  primary key (id_linea, tipo)
);

create index if not exists tarifa_linea_updated_by_idx
  on public.tarifa_linea (updated_by);

alter table public.tarifa_linea enable row level security;

revoke all on public.tarifa_linea from anon, authenticated;

grant select, insert, update, delete on public.tarifa_linea to authenticated;

drop policy if exists "tarifa_linea_select_authenticated" on public.tarifa_linea;
create policy "tarifa_linea_select_authenticated"
  on public.tarifa_linea
  for select
  to authenticated
  using (true);

drop policy if exists "tarifa_linea_write_admin" on public.tarifa_linea;
drop policy if exists "tarifa_linea_insert_admin" on public.tarifa_linea;
create policy "tarifa_linea_insert_admin"
  on public.tarifa_linea
  for insert
  to authenticated
  with check ((select public.is_admin()));

drop policy if exists "tarifa_linea_update_admin" on public.tarifa_linea;
create policy "tarifa_linea_update_admin"
  on public.tarifa_linea
  for update
  to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));

drop policy if exists "tarifa_linea_delete_admin" on public.tarifa_linea;
create policy "tarifa_linea_delete_admin"
  on public.tarifa_linea
  for delete
  to authenticated
  using ((select public.is_admin()));

create or replace function public.tg_tarifa_linea_audit()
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

revoke all on function public.tg_tarifa_linea_audit() from public, anon, authenticated;

drop trigger if exists trg_tarifa_linea_audit on public.tarifa_linea;
create trigger trg_tarifa_linea_audit
  before insert or update on public.tarifa_linea
  for each row execute function public.tg_tarifa_linea_audit();

notify pgrst, 'reload schema';
