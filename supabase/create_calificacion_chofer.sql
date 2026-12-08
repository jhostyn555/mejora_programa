-- Tabla de calificaciones de choferes por control/admin
-- Ejecutar en el SQL Editor de Supabase.
--
-- Permite que el personal de Control califique a los choferes con 1-5
-- estrellas y un comentario opcional. Los choferes pueden ver sus propias
-- calificaciones pero no modificarlas.

create table if not exists public.calificacion_chofer (
  id_calificacion serial primary key,
  id_chofer integer not null references public.chofer(id_chofer) on delete cascade,
  id_control integer references public.control(id_control),
  id_admin integer references public.administrador(id_admin),
  estrellas integer not null check (estrellas between 1 and 5),
  comentario text,
  fecha_hora timestamptz not null default now(),
  created_at timestamptz not null default now()
);

create index if not exists idx_calificacion_chofer_chofer
  on public.calificacion_chofer(id_chofer);

create index if not exists idx_calificacion_chofer_control
  on public.calificacion_chofer(id_control);

alter table public.calificacion_chofer enable row level security;

-- Chofer ve sus calificaciones; control/admin ven todas.
drop policy if exists "calificacion select self o gestores" on public.calificacion_chofer;
create policy "calificacion select self o gestores"
  on public.calificacion_chofer for select to authenticated
  using (
    id_chofer = public.my_chofer_id()
    or public.is_admin()
    or public.is_control()
  );

-- Solo control o admin pueden crear calificaciones.
drop policy if exists "calificacion write gestores" on public.calificacion_chofer;
create policy "calificacion write gestores"
  on public.calificacion_chofer for insert to authenticated
  with check (
    (id_control = public.my_control_id() or public.is_admin())
    and estrellas between 1 and 5
  );

-- Solo el creador puede actualizar sus calificaciones.
drop policy if exists "calificacion update gestores" on public.calificacion_chofer;
create policy "calificacion update gestores"
  on public.calificacion_chofer for update to authenticated
  using (id_control = public.my_control_id() or public.is_admin())
  with check (id_control = public.my_control_id() or public.is_admin());

-- Solo admin puede eliminar.
drop policy if exists "calificacion delete admin" on public.calificacion_chofer;
create policy "calificacion delete admin"
  on public.calificacion_chofer for delete to authenticated
  using (public.is_admin());

grant select, insert, update, delete on public.calificacion_chofer to authenticated;
grant usage, select on sequence public.calificacion_chofer_id_calificacion_seq to authenticated;

-- Funcion: promedio de calificaciones de un chofer.
create or replace function public.chofer_promedio_calificacion(p_id_chofer integer)
returns numeric language sql stable security definer set search_path = public as $$
  select coalesce(avg(estrellas)::numeric, 0)
  from public.calificacion_chofer
  where id_chofer = p_id_chofer;
$$;

-- Funcion: conteo de calificaciones de un chofer.
create or replace function public.chofer_total_calificaciones(p_id_chofer integer)
returns integer language sql stable security definer set search_path = public as $$
  select count(*)::integer
  from public.calificacion_chofer
  where id_chofer = p_id_chofer;
$$;

revoke all on function public.chofer_promedio_calificacion(integer) from public, anon;
revoke all on function public.chofer_total_calificaciones(integer) from public, anon;
grant execute on function public.chofer_promedio_calificacion(integer) to authenticated;
grant execute on function public.chofer_total_calificaciones(integer) to authenticated;

notify pgrst, 'reload schema';
