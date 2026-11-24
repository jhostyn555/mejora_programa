begin;

drop function if exists public.create_ruta_con_puntos(jsonb, jsonb);

create function public.create_ruta_con_puntos(
  p_ruta jsonb,
  p_puntos jsonb
)
returns integer
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_id_ruta integer;
  v_id_linea integer;
  v_punto jsonb;
  v_punto_id_linea integer;
begin
  if not (public.is_admin() or public.is_control()) then
    raise exception 'Solo un administrador o control puede crear rutas'
      using errcode = '42501';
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

  v_id_linea := nullif(p_ruta ->> 'id_linea', '')::integer;
  if v_id_linea is null then
    raise exception 'p_ruta.id_linea es obligatorio' using errcode = '22023';
  end if;
  if nullif(btrim(coalesce(p_ruta ->> 'nombre_ruta', '')), '') is null then
    raise exception 'p_ruta.nombre_ruta es obligatorio' using errcode = '22023';
  end if;

  insert into public.ruta (id_linea, nombre_ruta, descripcion_trazado, activo)
  values (
    v_id_linea,
    p_ruta ->> 'nombre_ruta',
    nullif(p_ruta ->> 'descripcion_trazado', ''),
    coalesce((p_ruta ->> 'activo')::boolean, true)
  )
  returning id_ruta into v_id_ruta;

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
      v_id_ruta,
      v_id_linea,
      v_punto ->> 'sentido',
      (v_punto ->> 'orden')::integer,
      v_punto ->> 'punto_tipo',
      v_punto ->> 'nombre',
      nullif(v_punto ->> 'latitud', '')::double precision,
      nullif(v_punto ->> 'longitud', '')::double precision
    );
  end loop;

  return v_id_ruta;
end;
$$;

revoke execute on function public.create_ruta_con_puntos(jsonb, jsonb) from public, anon;
grant execute on function public.create_ruta_con_puntos(jsonb, jsonb) to authenticated;

notify pgrst, 'reload schema';

commit;
