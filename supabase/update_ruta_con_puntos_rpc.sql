begin;

drop function if exists public.update_ruta_con_puntos(integer, jsonb, jsonb);

create function public.update_ruta_con_puntos(
  p_id_ruta integer,
  p_ruta jsonb,
  p_puntos jsonb
)
returns void
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_id_linea integer;
  v_ruta_id_linea integer;
  v_nombre_ruta text;
  v_punto jsonb;
  v_punto_id_linea integer;
begin
  if not (public.is_admin() or public.is_control()) then
    raise exception 'Solo un administrador o control puede editar rutas'
      using errcode = '42501';
  end if;

  if p_id_ruta is null or p_id_ruta <= 0 then
    raise exception 'p_id_ruta es obligatorio' using errcode = '22023';
  end if;
  if p_ruta is null or jsonb_typeof(p_ruta) <> 'object' then
    raise exception 'p_ruta debe ser un objeto jsonb' using errcode = '22023';
  end if;
  if p_puntos is null or jsonb_typeof(p_puntos) <> 'array' then
    raise exception 'p_puntos debe ser un arreglo jsonb' using errcode = '22023';
  end if;
  if jsonb_array_length(p_puntos) = 0 then
    raise exception 'La ruta debe incluir al menos un punto' using errcode = '22023';
  end if;

  select r.id_linea
    into v_id_linea
    from public.ruta as r
   where r.id_ruta = p_id_ruta
   for update;

  if not found then
    raise exception 'No existe la ruta %', p_id_ruta using errcode = '22023';
  end if;

  v_ruta_id_linea := nullif(p_ruta ->> 'id_linea', '')::integer;
  if v_ruta_id_linea is null then
    raise exception 'p_ruta.id_linea es obligatorio' using errcode = '22023';
  end if;
  if v_ruta_id_linea <> v_id_linea then
    raise exception 'No se puede cambiar la línea de una ruta existente'
      using errcode = '22023';
  end if;

  v_nombre_ruta := nullif(btrim(coalesce(p_ruta ->> 'nombre_ruta', '')), '');
  if v_nombre_ruta is null then
    raise exception 'p_ruta.nombre_ruta es obligatorio' using errcode = '22023';
  end if;
  if length(v_nombre_ruta) > 100 then
    raise exception 'p_ruta.nombre_ruta no puede superar 100 caracteres'
      using errcode = '22023';
  end if;

  update public.ruta
     set nombre_ruta = v_nombre_ruta,
         descripcion_trazado = nullif(p_ruta ->> 'descripcion_trazado', ''),
         activo = coalesce((p_ruta ->> 'activo')::boolean, activo)
   where id_ruta = p_id_ruta;

  delete from public.ruta_linea where id_ruta = p_id_ruta;

  for v_punto in
    select value from jsonb_array_elements(p_puntos) as t(value)
  loop
    if jsonb_typeof(v_punto) <> 'object' then
      raise exception 'Cada punto debe ser un objeto jsonb' using errcode = '22023';
    end if;

    v_punto_id_linea := nullif(v_punto ->> 'id_linea', '')::integer;
    if v_punto_id_linea is not null and v_punto_id_linea <> v_id_linea then
      raise exception 'punto.id_linea (%) no coincide con ruta.id_linea (%)',
        v_punto_id_linea, v_id_linea
        using errcode = '22023';
    end if;

    insert into public.ruta_linea (
      id_ruta, id_linea, sentido, orden, punto_tipo, nombre, latitud, longitud
    )
    values (
      p_id_ruta,
      v_id_linea,
      v_punto ->> 'sentido',
      (v_punto ->> 'orden')::integer,
      v_punto ->> 'punto_tipo',
      v_punto ->> 'nombre',
      nullif(v_punto ->> 'latitud', '')::double precision,
      nullif(v_punto ->> 'longitud', '')::double precision
    );
  end loop;
end;
$$;

revoke execute on function public.update_ruta_con_puntos(integer, jsonb, jsonb) from public, anon;
grant execute on function public.update_ruta_con_puntos(integer, jsonb, jsonb) to authenticated;

notify pgrst, 'reload schema';

commit;
