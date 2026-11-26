-- =============================================================================
-- aviso_titulo_migration.sql
--
-- 1. Los avisos tienen título (además del mensaje).
-- 2. Un aviso ya no exige un control: el administrador puede publicar avisos
--    generales sin que exista un control para esa línea. El control sigue
--    siendo obligatorio para los usuarios con rol control.
-- 3. create_aviso() acepta el título y resuelve el control emisor, con lo que
--    se elimina el error de clave foránea (aviso.id_control = 0) que mostraba
--    el panel al publicar un aviso.
--
-- IDEMPOTENTE: se puede ejecutar varias veces.
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 1. Título y control opcional
-- ---------------------------------------------------------------------------
alter table public.aviso
  add column if not exists titulo text not null default '';

alter table public.aviso
  alter column id_control drop not null;

create index if not exists aviso_id_control_idx
  on public.aviso (id_control);

-- ---------------------------------------------------------------------------
-- 2. RPC create_aviso con título
-- ---------------------------------------------------------------------------
drop function if exists public.create_aviso(integer, integer, text);

create or replace function public.create_aviso(
  p_titulo text default null,
  p_mensaje text default null,
  p_id_ruta integer default null,
  p_id_cliente integer default null
)
returns integer
language plpgsql
security definer
set search_path = 'pg_catalog', 'public'
as $fn$
declare
  v_control integer;
  v_id integer;
begin
  if not (public.is_control() or public.is_admin()) then
    raise exception 'Solo control o admin pueden emitir avisos';
  end if;

  v_control := public.my_control_id();

  if p_id_ruta is not null then
    select c.id_control into v_control
    from public.control c
    join public.ruta r on r.id_linea = c.id_linea
    where r.id_ruta = p_id_ruta
      and c.activo
      and (public.is_admin() or c.id_control = v_control)
    order by (c.id_control = r.id_control) desc nulls last, c.id_control
    limit 1;
  end if;

  if v_control is null and not public.is_admin() then
    raise exception 'El aviso requiere un control autorizado para la línea';
  end if;

  if nullif(btrim(p_mensaje), '') is null then
    raise exception 'El mensaje es obligatorio';
  end if;

  insert into public.aviso (
    titulo,
    id_control,
    id_ruta,
    id_cliente,
    mensaje,
    fecha_hora
  )
  values (
    coalesce(nullif(btrim(p_titulo), ''), left(btrim(p_mensaje), 80)),
    v_control,
    p_id_ruta,
    p_id_cliente,
    btrim(p_mensaje),
    now()
  )
  returning id_aviso into v_id;

  return v_id;
end;
$fn$;

-- ---------------------------------------------------------------------------
-- 3. Permisos
-- ---------------------------------------------------------------------------
revoke all on function public.create_aviso(text, text, integer, integer)
  from public, anon;
grant execute on function public.create_aviso(text, text, integer, integer)
  to authenticated;

notify pgrst, 'reload schema';
