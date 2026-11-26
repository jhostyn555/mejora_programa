create or replace function public.sync_vehiculo_live()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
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
$fn$;

revoke all on function public.sync_vehiculo_live() from public, anon, authenticated;

notify pgrst, 'reload schema';
