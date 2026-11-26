create table if not exists public.linea_mapa_visibilidad (
  id_linea integer primary key references public.linea (id_linea) on delete cascade,
  visible_en_cliente boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.ruta_gtfs_linea (
  codigo_ruta text primary key check (btrim(codigo_ruta) <> '' and char_length(codigo_ruta) <= 200),
  id_linea integer not null references public.linea (id_linea) on delete cascade,
  created_at timestamptz not null default now()
);

create index if not exists ruta_gtfs_linea_id_linea_idx
  on public.ruta_gtfs_linea (id_linea);

alter table public.vehiculo
  add column if not exists ubicacion_activa boolean not null default false;

create index if not exists vehiculo_live_linea_updated_idx
  on public.vehiculo (id_linea, updated_at desc)
  where activo = true and ubicacion_activa = true;

create table if not exists public.vehiculo_live (
  id_vehiculo integer primary key,
  id_linea integer not null,
  latitud double precision not null,
  longitud double precision not null,
  updated_at timestamptz not null,
  activo boolean not null,
  ubicacion_activa boolean not null
);

create index if not exists vehiculo_live_publico_idx
  on public.vehiculo_live (id_linea, updated_at desc)
  where activo = true and ubicacion_activa = true;

alter table public.vehiculo_live enable row level security;

drop policy if exists "vehiculo_live select visible" on public.vehiculo_live;

create policy "vehiculo_live select visible"
  on public.vehiculo_live for select to anon, authenticated
  using (
    activo = true
    and ubicacion_activa = true
    and updated_at >= pg_catalog.now() - interval '2 minutes'
    and exists (
      select 1
      from public.linea_mapa_visibilidad v
      where v.id_linea = public.vehiculo_live.id_linea
        and v.visible_en_cliente = true
    )
  );

create or replace function public.sync_vehiculo_live()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'DELETE' then
    delete from public.vehiculo_live where id_vehiculo = old.id_vehiculo;
    return old;
  end if;

  if tg_op = 'UPDATE' and new.id_vehiculo is distinct from old.id_vehiculo then
    delete from public.vehiculo_live where id_vehiculo = old.id_vehiculo;
  end if;

  delete from public.vehiculo_live where id_vehiculo = new.id_vehiculo;

  if new.id_linea is not null
     and new.latitud is not null
     and new.longitud is not null then
    insert into public.vehiculo_live (
      id_vehiculo, id_linea, latitud, longitud, updated_at, activo, ubicacion_activa
    )
    values (
      new.id_vehiculo, new.id_linea, new.latitud, new.longitud, new.updated_at, new.activo, new.ubicacion_activa
    )
    on conflict (id_vehiculo) do update
      set id_linea = excluded.id_linea,
          latitud = excluded.latitud,
          longitud = excluded.longitud,
          updated_at = excluded.updated_at,
          activo = excluded.activo,
          ubicacion_activa = excluded.ubicacion_activa;
  end if;

  return new;
end;
$$;

drop trigger if exists trg_sync_vehiculo_live on public.vehiculo;

create trigger trg_sync_vehiculo_live
after insert or update or delete on public.vehiculo
for each row execute function public.sync_vehiculo_live();

grant select on public.vehiculo_live to anon, authenticated;

alter table public.linea_mapa_visibilidad enable row level security;
alter table public.ruta_gtfs_linea enable row level security;

drop policy if exists "vehiculo select" on public.vehiculo;

create policy "vehiculo select own chofer"
  on public.vehiculo for select to authenticated
  using (id_chofer = public.my_chofer_id());

create policy "vehiculo select admin"
  on public.vehiculo for select to authenticated
  using (public.is_admin());

create policy "vehiculo select control linea"
  on public.vehiculo for select to authenticated
  using (
    exists (
      select 1
      from public.control c
      where c.id_control = public.my_control_id()
        and c.id_linea = public.vehiculo.id_linea
    )
  );

create policy "vehiculo select publico en vivo"
  on public.vehiculo for select to anon, authenticated
  using (
    activo = true
    and ubicacion_activa = true
    and updated_at >= now() - interval '2 minutes'
    and exists (
      select 1
      from public.linea_mapa_visibilidad v
      where v.id_linea = public.vehiculo.id_linea
        and v.visible_en_cliente = true
    )
  );

drop policy if exists "linea_punto_control select any" on public.linea_punto_control;

create policy "linea_punto_control select visible"
  on public.linea_punto_control for select to anon, authenticated
  using (
    exists (
      select 1
      from public.linea_mapa_visibilidad v
      where v.id_linea = public.linea_punto_control.id_linea
        and v.visible_en_cliente = true
    )
  );

create policy "linea_punto_control select admin"
  on public.linea_punto_control for select to authenticated
  using (public.is_admin());

create policy "linea_punto_control select control linea"
  on public.linea_punto_control for select to authenticated
  using (
    exists (
      select 1
      from public.control c
      where c.id_control = public.my_control_id()
        and c.id_linea = public.linea_punto_control.id_linea
    )
  );

drop policy if exists "linea_mapa_visibilidad select visible" on public.linea_mapa_visibilidad;
drop policy if exists "linea_mapa_visibilidad admin all" on public.linea_mapa_visibilidad;

create policy "linea_mapa_visibilidad select visible"
  on public.linea_mapa_visibilidad for select to anon, authenticated
  using (visible_en_cliente = true);

create policy "linea_mapa_visibilidad admin all"
  on public.linea_mapa_visibilidad for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists "ruta_gtfs_linea select any" on public.ruta_gtfs_linea;
drop policy if exists "ruta_gtfs_linea write admin" on public.ruta_gtfs_linea;

create policy "ruta_gtfs_linea select any"
  on public.ruta_gtfs_linea for select to anon, authenticated
  using (true);

create policy "ruta_gtfs_linea write admin"
  on public.ruta_gtfs_linea for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

revoke all on public.vehiculo from anon;
grant select (id_vehiculo, id_linea, latitud, longitud, updated_at, activo, ubicacion_activa) on public.vehiculo to anon;

grant select on public.linea_punto_control to anon;
grant select on public.linea_mapa_visibilidad to anon, authenticated;
grant select on public.ruta_gtfs_linea to anon, authenticated;

create or replace function public.set_linea_mapa_visibilidad(
  p_id_linea integer,
  p_visible boolean
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'Solo un administrador puede cambiar la visibilidad del mapa';
  end if;
  if p_id_linea is null or p_visible is null then
    raise exception 'Los parámetros de visibilidad son obligatorios';
  end if;
  if not exists (select 1 from public.linea l where l.id_linea = p_id_linea) then
    raise exception 'La línea no existe';
  end if;

  insert into public.linea_mapa_visibilidad (id_linea, visible_en_cliente, updated_at)
  values (p_id_linea, p_visible, pg_catalog.now())
  on conflict (id_linea) do update
    set visible_en_cliente = excluded.visible_en_cliente,
        updated_at = pg_catalog.now();
end;
$$;

create or replace function public.upsert_vehicle_location(
  new_lat double precision,
  new_lng double precision
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id_vehiculo integer;
begin
  if not public.is_chofer() then
    raise exception 'Solo un chofer puede actualizar la ubicación';
  end if;
  if new_lat is null or new_lng is null
     or new_lat < -90 or new_lat > 90
     or new_lng < -180 or new_lng > 180 then
    raise exception 'Latitud o longitud fuera de rango';
  end if;

  select v.id_vehiculo into v_id_vehiculo
  from public.vehiculo v
  where v.id_chofer = public.my_chofer_id()
    and v.activo = true
  order by v.id_vehiculo desc
  limit 1;

  if v_id_vehiculo is null then
    raise exception 'El chofer no tiene un vehículo activo';
  end if;

  update public.vehiculo v
     set latitud = new_lat,
         longitud = new_lng,
         updated_at = pg_catalog.now(),
         ubicacion_activa = true
   where v.id_vehiculo = v_id_vehiculo;
end;
$$;

create or replace function public.stop_vehicle_tracking()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.is_chofer() then
    raise exception 'Solo un chofer puede detener la ubicación';
  end if;

  update public.vehiculo v
     set ubicacion_activa = false,
         updated_at = pg_catalog.now()
   where v.id_vehiculo = (
     select v2.id_vehiculo
     from public.vehiculo v2
     where v2.id_chofer = public.my_chofer_id()
       and v2.activo = true
     order by v2.id_vehiculo desc
     limit 1
   );

  if not found then
    raise exception 'El chofer no tiene un vehículo activo';
  end if;
end;
$$;

create or replace function public.active_vehicles()
returns table (
  id_vehiculo integer,
  placa text,
  latitud double precision,
  longitud double precision,
  id_chofer integer,
  id_linea integer,
  nombre_linea text,
  nombre_chofer text
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not (public.is_admin() or public.is_control()) then
    raise exception 'Solo control o admin pueden ver vehículos activos';
  end if;

  return query
    select v.id_vehiculo,
           v.placa::text,
           v.latitud::double precision,
           v.longitud::double precision,
           v.id_chofer,
           v.id_linea,
           l.nombre_linea::text,
           coalesce(p.nombre, '')::text
      from public.vehiculo v
      left join public.linea l on l.id_linea = v.id_linea
      left join public.chofer ch on ch.id_chofer = v.id_chofer
      left join public.persona p on p.id_persona = ch.id_persona
     where v.activo = true
       and v.ubicacion_activa = true
       and v.updated_at >= pg_catalog.now() - interval '2 minutes'
     order by v.id_vehiculo;
end;
$$;

revoke all on function public.set_linea_mapa_visibilidad(integer, boolean) from public, anon, authenticated;
revoke all on function public.stop_vehicle_tracking() from public, anon, authenticated;
revoke all on function public.upsert_vehicle_location(double precision, double precision) from public, anon, authenticated;
revoke all on function public.active_vehicles() from public, anon, authenticated;

grant execute on function public.set_linea_mapa_visibilidad(integer, boolean) to authenticated;
grant execute on function public.stop_vehicle_tracking() to authenticated;
grant execute on function public.upsert_vehicle_location(double precision, double precision) to authenticated;
grant execute on function public.active_vehicles() to authenticated;

do $$
begin
  if exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'vehiculo'
  ) then
    alter publication supabase_realtime drop table public.vehiculo;
  end if;
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'vehiculo_live'
  ) then
    alter publication supabase_realtime add table public.vehiculo_live;
  end if;
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'linea_punto_control'
  ) then
    alter publication supabase_realtime add table public.linea_punto_control;
  end if;
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'linea_mapa_visibilidad'
  ) then
    alter publication supabase_realtime add table public.linea_mapa_visibilidad;
  end if;
end $$;
