begin;

create table if not exists public.ruta_linea (
  id_ruta_linea serial primary key,
  id_ruta integer not null
    references public.ruta(id_ruta) on delete cascade,
  id_linea integer not null
    references public.linea(id_linea) on delete cascade,
  sentido text not null check (sentido in ('ida', 'vuelta')),
  orden integer not null check (orden >= 1),
  punto_tipo text not null check (punto_tipo in ('origen', 'parada', 'destino', 'control')),
  nombre text not null check (char_length(btrim(nombre)) > 0),
  latitud double precision check (latitud between -90 and 90),
  longitud double precision check (longitud between -180 and 180),
  constraint ruta_linea_ruta_sentido_orden_key unique (id_ruta, sentido, orden),
  constraint ruta_linea_origen_orden_check
    check (sentido = 'vuelta' or punto_tipo <> 'origen' or orden = 1)
);

do $$
begin
  if (
    select count(*)
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'ruta_linea'
      and column_name in (
        'id_ruta_linea', 'id_ruta', 'id_linea', 'sentido', 'orden',
        'punto_tipo', 'nombre', 'latitud', 'longitud'
      )
  ) <> 9 then
    raise exception 'public.ruta_linea no tiene la estructura esperada';
  end if;
end $$;

create unique index if not exists ruta_id_ruta_id_linea_uq
  on public.ruta (id_ruta, id_linea);

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'ruta_linea_ruta_linea_fkey'
      and conrelid = 'public.ruta_linea'::regclass
  ) then
    alter table public.ruta_linea
      add constraint ruta_linea_ruta_linea_fkey
      foreign key (id_ruta, id_linea)
      references public.ruta (id_ruta, id_linea)
      on delete cascade;
  end if;
end $$;

create index if not exists ruta_linea_id_linea_idx
  on public.ruta_linea (id_linea);

alter table public.ruta_linea enable row level security;

drop policy if exists "ruta_linea select any" on public.ruta_linea;
create policy "ruta_linea select any"
  on public.ruta_linea for select to anon, authenticated
  using (true);

drop policy if exists "ruta_linea write admin control" on public.ruta_linea;
drop policy if exists "ruta_linea insert admin control" on public.ruta_linea;
drop policy if exists "ruta_linea update admin control" on public.ruta_linea;
drop policy if exists "ruta_linea delete admin control" on public.ruta_linea;

create policy "ruta_linea insert admin control"
  on public.ruta_linea for insert to authenticated
  with check ((select public.is_admin()) or (select public.is_control()));

create policy "ruta_linea update admin control"
  on public.ruta_linea for update to authenticated
  using ((select public.is_admin()) or (select public.is_control()))
  with check ((select public.is_admin()) or (select public.is_control()));

create policy "ruta_linea delete admin control"
  on public.ruta_linea for delete to authenticated
  using ((select public.is_admin()) or (select public.is_control()));

grant select on public.ruta_linea to anon, authenticated;
grant select, insert, update, delete on public.ruta_linea to authenticated;
grant usage, select on sequence public.ruta_linea_id_ruta_linea_seq to authenticated;

notify pgrst, 'reload schema';

commit;
