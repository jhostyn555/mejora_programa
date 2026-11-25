-- =============================================================================
-- role_dependency_migration.sql
--
-- Un usuario tiene un solo rol vigente y, por lo tanto, un único registro
-- relacional activo:
--
--     cliente  -> public.cliente
--     chofer   -> public.chofer (+ vehículo activo)
--     control  -> public.control (+ línea)
--     admin    -> ninguno de los anteriores
--
-- Al cambiar de rol NO se borra nada: el registro del rol anterior queda con
-- activo = false. Así se conservan historiales, multas, avisos y pagos, pero
-- desaparecen los "datos fantasma" (un control que además figuraba como
-- cliente, un chofer retirado con vehículo activo, etc.).
--
-- IDEMPOTENTE: se puede ejecutar varias veces.
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 1. Helpers: sólo cuentan los registros vigentes.
-- ---------------------------------------------------------------------------
create or replace function public.my_cliente_id()
returns integer
language sql
stable
security definer
set search_path = 'pg_catalog', 'public'
as $fn$
  select c.id_cliente
  from public.cliente c
  where c.id_persona = public.my_persona_id()
    and c.activo
  order by c.id_cliente
  limit 1;
$fn$;

create or replace function public.my_chofer_id()
returns integer
language sql
stable
security definer
set search_path = 'pg_catalog', 'public'
as $fn$
  select c.id_chofer
  from public.chofer c
  where c.id_persona = public.my_persona_id()
    and c.activo
  order by c.id_chofer
  limit 1;
$fn$;

create or replace function public.my_control_id()
returns integer
language sql
stable
security definer
set search_path = 'pg_catalog', 'public'
as $fn$
  select c.id_control
  from public.control c
  where c.id_persona = public.my_persona_id()
    and c.activo
  order by c.id_control
  limit 1;
$fn$;

-- ---------------------------------------------------------------------------
-- 2. Un solo registro vigente por persona y por rol.
-- ---------------------------------------------------------------------------
create unique index if not exists cliente_activo_por_persona_idx
  on public.cliente (id_persona)
  where activo;

create unique index if not exists chofer_activo_por_persona_idx
  on public.chofer (id_persona)
  where activo;

create unique index if not exists control_activo_por_persona_idx
  on public.control (id_persona)
  where activo;

-- ---------------------------------------------------------------------------
-- 3. Sincronización de registros de rol (sin línea explícita).
-- ---------------------------------------------------------------------------
create or replace function public.sync_role_records(target uuid)
returns void
language plpgsql
security definer
set search_path = 'pg_catalog', 'public'
as $fn$
declare
  v_role public.app_role;
  v_nombre text;
  v_email text;
  v_persona integer;
  v_linea integer;
begin
  select p.role, p.full_name into v_role, v_nombre
  from public.profiles p
  where p.id = target;

  if v_role is null then
    return;
  end if;

  select u.email::text into v_email
  from auth.users u
  where u.id = target;

  insert into public.usuario (id_usuario, email)
  values (target, coalesce(v_email, ''))
  on conflict (id_usuario) do update
    set email = excluded.email,
        updated_at = now();

  select pe.id_persona into v_persona
  from public.persona pe
  where pe.id_usuario = target
  order by pe.id_persona
  limit 1;

  if v_persona is null then
    insert into public.persona (id_usuario, nombre, activo)
    values (
      target,
      coalesce(nullif(v_nombre, ''), split_part(coalesce(v_email, ''), '@', 1)),
      true
    )
    returning id_persona into v_persona;
  end if;

  -- Cliente vigente sólo para el rol cliente.
  update public.cliente
  set activo = false,
      updated_at = now()
  where id_persona = v_persona
    and activo;

  if v_role = 'cliente' then
    update public.cliente
    set activo = true,
        updated_at = now()
    where id_cliente = (
      select max(c.id_cliente)
      from public.cliente c
      where c.id_persona = v_persona
    );

    if not found then
      insert into public.cliente (id_persona, tipo_cliente, activo)
      values (v_persona, 'normal', true);
    end if;
  end if;

  -- Chofer vigente sólo para el rol chofer.
  update public.chofer
  set activo = false,
      updated_at = now()
  where id_persona = v_persona
    and activo;

  if v_role::text in ('chofer', 'transportista') then
    update public.chofer
    set activo = true,
        updated_at = now()
    where id_chofer = (
      select max(c.id_chofer)
      from public.chofer c
      where c.id_persona = v_persona
    );

    if not found then
      insert into public.chofer (id_persona, licencia, activo)
      values (
        v_persona,
        'AUTO-' || replace(target::text, '-', ''),
        true
      );
    end if;
  else
    -- Un chofer inactivo no puede seguir teniendo vehículos activos.
    update public.vehiculo v
    set activo = false,
        updated_at = now()
    where v.activo
      and v.id_chofer in (
        select c.id_chofer
        from public.chofer c
        where c.id_persona = v_persona
      );
  end if;

  -- Control vigente sólo para el rol control; siempre con una línea.
  update public.control
  set id_linea = null,
      activo = false,
      updated_at = now()
  where id_persona = v_persona
    and (activo or id_linea is not null);

  if v_role = 'control' then
    update public.control
    set id_linea = coalesce(
          id_linea,
          (
            select l.id_linea
            from public.linea l
            where l.activo
            order by l.id_linea
            limit 1
          )
        ),
        activo = true,
        updated_at = now()
    where id_control = (
      select max(c.id_control)
      from public.control c
      where c.id_persona = v_persona
    );

    if not found then
      select l.id_linea into v_linea
      from public.linea l
      where l.activo
      order by l.id_linea
      limit 1;

      insert into public.control (id_persona, id_admin, id_linea, activo)
      values (v_persona, null, v_linea, true);
    end if;
  end if;
end;
$fn$;

-- ---------------------------------------------------------------------------
-- 4. Sincronización con línea: controla la línea del control y el vehículo
--    vigente del chofer.
-- ---------------------------------------------------------------------------
create or replace function public.sync_role_records_with_line(
  target uuid,
  p_linea integer
)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_role public.app_role;
  v_persona integer;
  v_chofer integer;
  v_vehiculo_activo integer;
  v_vehiculo integer;
begin
  perform public.sync_role_records(target);

  select p.role into v_role
  from public.profiles p
  where p.id = target;

  if v_role is null then
    return;
  end if;

  select pe.id_persona into v_persona
  from public.persona pe
  where pe.id_usuario = target
  order by pe.id_persona
  limit 1;

  if v_persona is null then
    return;
  end if;

  if v_role = 'control' then
    update public.control
    set id_linea = p_linea,
        activo = true,
        updated_at = now()
    where id_control = (
      select max(c.id_control)
      from public.control c
      where c.id_persona = v_persona
    );
  end if;

  if v_role::text in ('chofer', 'transportista') then
    select c.id_chofer into v_chofer
    from public.chofer c
    where c.id_persona = v_persona
      and c.activo
    order by c.id_chofer desc
    limit 1;

    if v_chofer is not null then
      select v.id_vehiculo into v_vehiculo_activo
      from public.vehiculo v
      where v.id_chofer = v_chofer
        and v.activo
      order by v.id_vehiculo desc
      limit 1
      for update;

      update public.vehiculo
      set activo = false,
          updated_at = now()
      where id_chofer = v_chofer
        and activo is distinct from false;

      if v_vehiculo_activo is null then
        select v.id_vehiculo into v_vehiculo
        from public.vehiculo v
        where v.id_chofer = v_chofer
        order by v.id_vehiculo desc
        limit 1
        for update;
      else
        v_vehiculo := v_vehiculo_activo;
      end if;

      if v_vehiculo is null then
        insert into public.vehiculo (placa, id_chofer, id_linea, activo)
        values (
          'PEND-' || substr(md5(target::text), 1, 12),
          v_chofer,
          p_linea,
          true
        );
      else
        update public.vehiculo
        set id_linea = p_linea,
            activo = true,
            updated_at = now()
        where id_vehiculo = v_vehiculo;
      end if;
    end if;
  else
    update public.vehiculo v
    set activo = false,
        updated_at = now()
    where v.activo
      and v.id_chofer in (
        select c.id_chofer
        from public.chofer c
        where c.id_persona = v_persona
      );
  end if;
end;
$fn$;

revoke all on function public.sync_role_records_with_line(uuid, integer)
  from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 5. Promoción rápida a control: también deja la dependencia creada.
-- ---------------------------------------------------------------------------
create or replace function public.promote_to_control(target uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_linea integer;
begin
  if not public.is_admin() then
    raise exception 'Solo un administrador puede asignar el rol de control';
  end if;

  perform 1
  from public.profiles
  where id = target and role = 'cliente'
  for update;

  if not found then
    raise exception 'Solo un cliente puede promoverse a control';
  end if;

  select l.id_linea into v_linea
  from public.linea l
  where l.activo
  order by l.id_linea
  limit 1;

  if v_linea is null then
    raise exception 'No hay línea activa para asignar el rol control';
  end if;

  update public.profiles
  set role = 'control',
      requested_role = null
  where id = target;

  perform public.sync_role_records_with_line(target, v_linea);
end;
$fn$;

revoke all on function public.promote_to_control(uuid) from public, anon;
grant execute on function public.promote_to_control(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 6. Reparación de datos existentes: cada perfil queda con su registro vigente
--    y los registros de roles anteriores se desactivan (no se borran).
-- ---------------------------------------------------------------------------
do $backfill$
declare
  v_id uuid;
begin
  for v_id in select id from public.profiles loop
    perform public.sync_role_records(v_id);
  end loop;
end;
$backfill$;

-- ---------------------------------------------------------------------------
-- 7. Permisos
-- ---------------------------------------------------------------------------
revoke all on function public.my_cliente_id() from public, anon;
revoke all on function public.my_chofer_id() from public, anon;
revoke all on function public.my_control_id() from public, anon;
grant execute on function public.my_cliente_id() to authenticated;
grant execute on function public.my_chofer_id() to authenticated;
grant execute on function public.my_control_id() to authenticated;

revoke all on function public.sync_role_records(uuid) from public, anon, authenticated;

notify pgrst, 'reload schema';
