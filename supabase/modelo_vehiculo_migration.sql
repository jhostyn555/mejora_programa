create table if not exists public.tipo_vehiculo (
  id_tipo_vehiculo serial primary key,
  nombre text not null,
  activo boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id)
);

create table if not exists public.marca_vehiculo (
  id_marca_vehiculo serial primary key,
  id_tipo_vehiculo integer,
  nombre text not null,
  activo boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id)
);

create table if not exists public.modelo_vehiculo (
  id_modelo serial primary key,
  id_tipo_vehiculo integer,
  id_marca_vehiculo integer,
  nombre text not null,
  activo boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id)
);

alter table public.tipo_vehiculo add column if not exists activo boolean not null default true;
alter table public.tipo_vehiculo add column if not exists created_at timestamptz not null default now();
alter table public.tipo_vehiculo add column if not exists updated_at timestamptz not null default now();
alter table public.tipo_vehiculo add column if not exists updated_by uuid references auth.users(id);

alter table public.marca_vehiculo add column if not exists id_tipo_vehiculo integer;
alter table public.marca_vehiculo add column if not exists activo boolean not null default true;
alter table public.marca_vehiculo add column if not exists created_at timestamptz not null default now();
alter table public.marca_vehiculo add column if not exists updated_at timestamptz not null default now();
alter table public.marca_vehiculo add column if not exists updated_by uuid references auth.users(id);

alter table public.modelo_vehiculo add column if not exists id_tipo_vehiculo integer;
alter table public.modelo_vehiculo add column if not exists id_marca_vehiculo integer;
alter table public.modelo_vehiculo add column if not exists activo boolean not null default true;
alter table public.modelo_vehiculo add column if not exists created_at timestamptz not null default now();
alter table public.modelo_vehiculo add column if not exists updated_at timestamptz not null default now();
alter table public.modelo_vehiculo add column if not exists updated_by uuid references auth.users(id);

insert into public.tipo_vehiculo (nombre, activo)
values ('Trufi', true), ('Micro', true), ('Coaster', true)
on conflict do nothing;

insert into public.marca_vehiculo (id_tipo_vehiculo, nombre, activo)
select t.id_tipo_vehiculo, m.nombre, true
from public.tipo_vehiculo t
cross join (values ('Toyota'), ('Nissan'), ('Mazda')) as m(nombre)
where t.nombre = 'Trufi'
  and not exists (
    select 1 from public.marca_vehiculo mv
    where mv.id_tipo_vehiculo = t.id_tipo_vehiculo and lower(mv.nombre) = lower(m.nombre)
  );

insert into public.modelo_vehiculo (id_tipo_vehiculo, id_marca_vehiculo, nombre, activo)
select t.id_tipo_vehiculo, mv.id_marca_vehiculo, mo.nombre, true
from public.tipo_vehiculo t
cross join (values
  ('Corolla', 'toyota'),
  ('Sentra', 'nissan'),
  ('Mazda 3', 'mazda')
) as mo(nombre, marca)
join public.marca_vehiculo mv
  on mv.id_tipo_vehiculo = t.id_tipo_vehiculo
 and lower(mv.nombre) = mo.marca
where t.nombre = 'Trufi'
  and not exists (
    select 1 from public.modelo_vehiculo mm
    where mm.id_tipo_vehiculo = t.id_tipo_vehiculo
      and mm.id_marca_vehiculo = mv.id_marca_vehiculo
      and lower(mm.nombre) = lower(mo.nombre)
  );

create unique index if not exists tipo_vehiculo_nombre_uniq
  on public.tipo_vehiculo (lower(nombre));
create unique index if not exists marca_vehiculo_tipo_nombre_uniq
  on public.marca_vehiculo (id_tipo_vehiculo, lower(nombre));
create unique index if not exists modelo_vehiculo_tipo_marca_nombre_uniq
  on public.modelo_vehiculo (id_tipo_vehiculo, id_marca_vehiculo, lower(nombre));
create index if not exists marca_vehiculo_id_tipo_vehiculo_idx
  on public.marca_vehiculo (id_tipo_vehiculo);
create index if not exists modelo_vehiculo_id_tipo_vehiculo_idx
  on public.modelo_vehiculo (id_tipo_vehiculo);
create index if not exists modelo_vehiculo_id_marca_vehiculo_idx
  on public.modelo_vehiculo (id_marca_vehiculo);
create unique index if not exists marca_vehiculo_id_marca_tipo_uniq
  on public.marca_vehiculo (id_marca_vehiculo, id_tipo_vehiculo);
create unique index if not exists modelo_vehiculo_id_modelo_tipo_marca_uniq
  on public.modelo_vehiculo (id_modelo, id_tipo_vehiculo, id_marca_vehiculo);

alter table public.tipo_vehiculo enable row level security;
alter table public.marca_vehiculo enable row level security;
alter table public.modelo_vehiculo enable row level security;

drop policy if exists "tipo vehiculo select" on public.tipo_vehiculo;
create policy "tipo vehiculo select"
  on public.tipo_vehiculo for select to authenticated
  using (activo or public.is_admin());
drop policy if exists "tipo vehiculo write admin" on public.tipo_vehiculo;
create policy "tipo vehiculo write admin"
  on public.tipo_vehiculo for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists "marca vehiculo select" on public.marca_vehiculo;
create policy "marca vehiculo select"
  on public.marca_vehiculo for select to authenticated
  using (activo or public.is_admin());
drop policy if exists "marca vehiculo write admin" on public.marca_vehiculo;
create policy "marca vehiculo write admin"
  on public.marca_vehiculo for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists "modelo vehiculo select" on public.modelo_vehiculo;
create policy "modelo vehiculo select"
  on public.modelo_vehiculo for select to authenticated
  using (activo or public.is_admin());
drop policy if exists "modelo vehiculo write admin" on public.modelo_vehiculo;
create policy "modelo vehiculo write admin"
  on public.modelo_vehiculo for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

grant select, insert, update, delete on public.tipo_vehiculo to authenticated;
grant select, insert, update, delete on public.marca_vehiculo to authenticated;
grant select, insert, update, delete on public.modelo_vehiculo to authenticated;
grant usage, select on sequence public.tipo_vehiculo_id_tipo_vehiculo_seq to authenticated;
grant usage, select on sequence public.marca_vehiculo_id_marca_vehiculo_seq to authenticated;
grant usage, select on sequence public.modelo_vehiculo_id_modelo_seq to authenticated;
revoke trigger, references, truncate on public.tipo_vehiculo from anon, authenticated;
revoke trigger, references, truncate on public.marca_vehiculo from anon, authenticated;
revoke trigger, references, truncate on public.modelo_vehiculo from anon, authenticated;

create or replace function public.tg_catalogo_vehiculo_audit()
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

revoke all on function public.tg_catalogo_vehiculo_audit() from public, anon, authenticated;

drop trigger if exists trg_tipo_vehiculo_audit on public.tipo_vehiculo;
create trigger trg_tipo_vehiculo_audit
  before insert or update on public.tipo_vehiculo
  for each row execute function public.tg_catalogo_vehiculo_audit();

drop trigger if exists trg_marca_vehiculo_audit on public.marca_vehiculo;
create trigger trg_marca_vehiculo_audit
  before insert or update on public.marca_vehiculo
  for each row execute function public.tg_catalogo_vehiculo_audit();

drop trigger if exists trg_modelo_vehiculo_audit on public.modelo_vehiculo;
create trigger trg_modelo_vehiculo_audit
  before insert or update on public.modelo_vehiculo
  for each row execute function public.tg_catalogo_vehiculo_audit();

drop trigger if exists trg_modelo_vehiculo_audit_legacy on public.modelo_vehiculo;

alter table public.vehiculo add column if not exists id_tipo_vehiculo integer;
alter table public.vehiculo add column if not exists id_marca_vehiculo integer;
alter table public.vehiculo add column if not exists id_modelo_vehiculo integer;

update public.vehiculo v
set id_tipo_vehiculo = t.id_tipo_vehiculo
from public.tipo_vehiculo t
where v.id_tipo_vehiculo is null
  and lower(trim(v.tipo_vehiculo)) = lower(t.nombre);

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'vehiculo_id_tipo_vehiculo_fkey_cat') then
    alter table public.vehiculo
      add constraint vehiculo_id_tipo_vehiculo_fkey_cat
      foreign key (id_tipo_vehiculo) references public.tipo_vehiculo (id_tipo_vehiculo)
      on delete set null;
  end if;
  if not exists (select 1 from pg_constraint where conname = 'marca_vehiculo_id_tipo_vehiculo_fkey_cat') then
    alter table public.marca_vehiculo
      add constraint marca_vehiculo_id_tipo_vehiculo_fkey_cat
      foreign key (id_tipo_vehiculo) references public.tipo_vehiculo (id_tipo_vehiculo)
      on delete set null;
  end if;
  if not exists (select 1 from pg_constraint where conname = 'modelo_vehiculo_id_tipo_vehiculo_fkey_cat') then
    alter table public.modelo_vehiculo
      add constraint modelo_vehiculo_id_tipo_vehiculo_fkey_cat
      foreign key (id_tipo_vehiculo) references public.tipo_vehiculo (id_tipo_vehiculo)
      on delete set null;
  end if;
  if not exists (select 1 from pg_constraint where conname = 'modelo_vehiculo_id_marca_vehiculo_fkey_cat') then
    alter table public.modelo_vehiculo
      add constraint modelo_vehiculo_id_marca_vehiculo_fkey_cat
      foreign key (id_marca_vehiculo) references public.marca_vehiculo (id_marca_vehiculo)
      on delete set null;
  end if;
  if not exists (select 1 from pg_constraint where conname = 'vehiculo_marca_tipo_fkey_cat') then
    alter table public.vehiculo
      add constraint vehiculo_marca_tipo_fkey_cat
      foreign key (id_marca_vehiculo, id_tipo_vehiculo)
      references public.marca_vehiculo (id_marca_vehiculo, id_tipo_vehiculo)
      on delete set null;
  end if;
  if not exists (select 1 from pg_constraint where conname = 'vehiculo_modelo_tipo_marca_fkey_cat') then
    alter table public.vehiculo
      add constraint vehiculo_modelo_tipo_marca_fkey_cat
      foreign key (id_modelo_vehiculo, id_tipo_vehiculo, id_marca_vehiculo)
      references public.modelo_vehiculo (id_modelo, id_tipo_vehiculo, id_marca_vehiculo)
      on delete set null;
  end if;
end;
$$;

create index if not exists vehiculo_id_tipo_vehiculo_idx
  on public.vehiculo (id_tipo_vehiculo);
create index if not exists vehiculo_id_marca_vehiculo_idx
  on public.vehiculo (id_marca_vehiculo);
create index if not exists vehiculo_id_modelo_vehiculo_idx
  on public.vehiculo (id_modelo_vehiculo);

create table if not exists public.historial_vehiculo_registro (
  id_historial bigserial primary key,
  id_vehiculo integer not null,
  placa text,
  tipo_vehiculo text,
  tipo_nombre text,
  marca_nombre text,
  modelo_nombre text,
  descripcion text,
  asientos_totales integer,
  id_chofer integer,
  chofer_nombre text,
  id_linea integer,
  activo boolean,
  fecha timestamptz not null default now()
);

alter table public.historial_vehiculo_registro enable row level security;

drop policy if exists "historial vehiculo select admin" on public.historial_vehiculo_registro;
create policy "historial vehiculo select admin"
  on public.historial_vehiculo_registro for select to authenticated
  using (public.is_admin());

grant select on public.historial_vehiculo_registro to authenticated;
revoke insert, update, delete, trigger, references, truncate on public.historial_vehiculo_registro from anon, authenticated;
create index if not exists historial_vehiculo_registro_id_vehiculo_fecha_idx
  on public.historial_vehiculo_registro (id_vehiculo, fecha desc);

create or replace function public.tg_vehiculo_historial_catalogo()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.historial_vehiculo_registro (
    id_vehiculo, placa, tipo_vehiculo, tipo_nombre, marca_nombre, modelo_nombre,
    descripcion, asientos_totales, id_chofer, chofer_nombre, id_linea, activo, fecha
  )
  select
    new.id_vehiculo,
    new.placa,
    new.tipo_vehiculo,
    coalesce(t.nombre, new.tipo_vehiculo, ''),
    coalesce(m.nombre, ''),
    coalesce(mo.nombre, ''),
    coalesce(new.descripcion, ''),
    new.asientos_totales,
    new.id_chofer,
    coalesce(pe.nombre, ''),
    new.id_linea,
    new.activo,
    now()
  from (select 1) as origen
  left join public.tipo_vehiculo t on t.id_tipo_vehiculo = new.id_tipo_vehiculo
  left join public.marca_vehiculo m on m.id_marca_vehiculo = new.id_marca_vehiculo
  left join public.modelo_vehiculo mo on mo.id_modelo = new.id_modelo_vehiculo
  left join public.chofer c on c.id_chofer = new.id_chofer
  left join public.persona pe on pe.id_persona = c.id_persona;
  return new;
end;
$$;

revoke all on function public.tg_vehiculo_historial_catalogo() from public, anon, authenticated;

drop trigger if exists trg_vehiculo_historial_catalogo on public.vehiculo;
create trigger trg_vehiculo_historial_catalogo
  after insert or update of
    placa, tipo_vehiculo, descripcion, asientos_totales, id_linea, id_chofer,
    activo, id_tipo_vehiculo, id_marca_vehiculo, id_modelo_vehiculo
  on public.vehiculo
  for each row execute function public.tg_vehiculo_historial_catalogo();

create or replace function public.validar_catalogo_vehiculo(
  p_id_tipo integer,
  p_id_marca integer,
  p_id_modelo integer,
  p_type text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_nombre text;
begin
  if p_id_tipo is not null then
    select nombre into v_nombre
    from public.tipo_vehiculo
    where id_tipo_vehiculo = p_id_tipo and activo;
    if not found or v_nombre is distinct from p_type then
      raise exception 'El tipo de vehículo seleccionado no es válido';
    end if;
  end if;

  if p_id_marca is not null and p_id_tipo is null then
    raise exception 'Selecciona el tipo antes de la marca';
  end if;

  if p_id_modelo is not null and (p_id_tipo is null or p_id_marca is null) then
    raise exception 'Selecciona el tipo y la marca antes del modelo';
  end if;

  if p_id_marca is not null and not exists (
    select 1 from public.marca_vehiculo
    where id_marca_vehiculo = p_id_marca
      and id_tipo_vehiculo = p_id_tipo
      and activo
  ) then
    raise exception 'La marca seleccionada no pertenece al tipo';
  end if;

  if p_id_modelo is not null and not exists (
    select 1 from public.modelo_vehiculo
    where id_modelo = p_id_modelo
      and id_tipo_vehiculo = p_id_tipo
      and id_marca_vehiculo = p_id_marca
      and activo
  ) then
    raise exception 'El modelo seleccionado no pertenece a la marca y al tipo';
  end if;
end;
$$;

revoke all on function public.validar_catalogo_vehiculo(integer, integer, integer, text) from public, anon, authenticated;

drop function if exists public.save_driver_vehicle(text, text, text, text, integer, integer);
drop function if exists public.save_driver_vehicle_catalogo(text, text, text, text, integer, integer, integer, integer, integer);

create or replace function public.save_driver_vehicle(
  p_license text,
  p_plate text,
  p_type text,
  p_description text,
  p_seats integer,
  p_line integer,
  p_id_tipo integer default null,
  p_id_marca integer default null,
  p_id_modelo integer default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  driver_id integer;
  vehicle_id integer;
begin
  if auth.uid() is null or not public.is_chofer() then
    raise exception 'Solo un chofer puede registrar su vehículo';
  end if;
  if p_license is null or length(trim(p_license)) not between 1 and 50
     or upper(trim(p_license)) like 'AUTO-%' then
    raise exception 'Escribe tu licencia real (máximo 50 caracteres)';
  end if;
  if p_plate is null or length(trim(p_plate)) not between 1 and 20 then
    raise exception 'Escribe una placa válida (máximo 20 caracteres)';
  end if;
  if p_type is null or p_type not in ('Trufi', 'Micro', 'Coaster') then
    raise exception 'Selecciona Trufi, Micro o Coaster';
  end if;
  perform public.validar_catalogo_vehiculo(p_id_tipo, p_id_marca, p_id_modelo, p_type);
  if p_seats is null or p_seats not between 1 and 100 then
    raise exception 'La capacidad debe estar entre 1 y 100 asientos';
  end if;
  if p_description is null or length(trim(p_description)) not between 1 and 500 then
    raise exception 'Describe el vehículo (máximo 500 caracteres)';
  end if;
  if not exists (select 1 from public.linea where id_linea = p_line and activo) then
    raise exception 'Selecciona una línea activa';
  end if;
  select c.id_chofer into driver_id from public.chofer c
    where c.id_persona = public.my_persona_id() for update;
  if driver_id is null then
    raise exception 'Tu cuenta aún no tiene registro de chofer. Contacta al administrador';
  end if;
  select v.id_vehiculo into vehicle_id from public.vehiculo v
    where v.id_chofer = driver_id order by v.id_vehiculo limit 1 for update;
  update public.chofer set licencia = trim(p_license), updated_at = now()
    where id_chofer = driver_id;
  if vehicle_id is null then
    insert into public.vehiculo (
      placa, id_chofer, id_linea, tipo_vehiculo, descripcion, asientos_totales,
      id_tipo_vehiculo, id_marca_vehiculo, id_modelo_vehiculo
    )
    values (
      upper(trim(p_plate)), driver_id, p_line, p_type, trim(p_description), p_seats,
      p_id_tipo, p_id_marca, p_id_modelo
    );
  else
    if exists (select 1 from public.vehiculo where id_vehiculo = vehicle_id and asientos_ocupados > p_seats) then
      raise exception 'La capacidad no puede ser menor que los asientos ocupados';
    end if;
    update public.vehiculo set placa = upper(trim(p_plate)), id_linea = p_line,
      tipo_vehiculo = p_type, descripcion = trim(p_description), asientos_totales = p_seats,
      id_tipo_vehiculo = p_id_tipo, id_marca_vehiculo = p_id_marca,
      id_modelo_vehiculo = p_id_modelo, updated_at = now()
      where id_vehiculo = vehicle_id;
  end if;
end;
$$;

drop function if exists public.admin_save_driver_vehicle(uuid, text, text, text, text, integer, integer);
drop function if exists public.admin_save_driver_vehicle_catalogo(uuid, text, text, text, text, integer, integer, integer, integer, integer);

create or replace function public.admin_save_driver_vehicle(
  target uuid,
  p_license text,
  p_plate text,
  p_type text,
  p_description text,
  p_seats integer,
  p_line integer,
  p_id_tipo integer default null,
  p_id_marca integer default null,
  p_id_modelo integer default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_role_text text;
  v_persona integer;
  v_chofer integer;
  v_vehiculo integer;
  v_ocupados integer;
begin
  if auth.uid() is null or not public.is_admin() then
    raise exception 'Solo un administrador puede editar datos de chofer';
  end if;
  if target = auth.uid() then
    raise exception 'Un administrador no puede editar sus propios datos de chofer';
  end if;

  perform 1 from public.profiles where id = target for update;
  if not found then
    raise exception 'Usuario no encontrado';
  end if;

  select role::text into v_role_text from public.profiles where id = target;
  if v_role_text not in ('chofer', 'transportista') then
    raise exception 'El usuario seleccionado no es chofer';
  end if;

  if p_license is null or length(trim(p_license)) not between 1 and 50
     or upper(trim(p_license)) like 'AUTO-%' then
    raise exception 'Escribe la licencia real (máximo 50 caracteres)';
  end if;
  if p_plate is null or length(trim(p_plate)) not between 1 and 20
     or upper(trim(p_plate)) like 'PEND-%' then
    raise exception 'Escribe una placa válida (máximo 20 caracteres)';
  end if;
  if p_type is null or p_type not in ('Trufi', 'Micro', 'Coaster') then
    raise exception 'Selecciona Trufi, Micro o Coaster';
  end if;
  perform public.validar_catalogo_vehiculo(p_id_tipo, p_id_marca, p_id_modelo, p_type);
  if p_description is null or length(trim(p_description)) not between 1 and 500 then
    raise exception 'Describe el vehículo (máximo 500 caracteres)';
  end if;
  if p_seats is null or p_seats not between 1 and 100 then
    raise exception 'La capacidad debe estar entre 1 y 100 asientos';
  end if;
  if not exists (select 1 from public.linea l where l.id_linea = p_line and l.activo) then
    raise exception 'Selecciona una línea activa';
  end if;

  perform public.sync_role_records_with_line(target, p_line);

  select pe.id_persona into v_persona
  from public.persona pe
  where pe.id_usuario = target
  limit 1;
  if v_persona is null then
    raise exception 'El usuario no tiene persona asociada';
  end if;

  select c.id_chofer into v_chofer
  from public.chofer c
  where c.id_persona = v_persona
  limit 1
  for update;
  if v_chofer is null then
    raise exception 'El usuario aún no tiene registro de chofer';
  end if;

  select v.id_vehiculo, v.asientos_ocupados
  into v_vehiculo, v_ocupados
  from public.vehiculo v
  where v.id_chofer = v_chofer
    and v.activo
  order by v.id_vehiculo desc
  limit 1
  for update;

  if v_vehiculo is null then
    raise exception 'El chofer no tiene vehículo activo';
  end if;
  if v_ocupados > p_seats then
    raise exception 'La capacidad no puede ser menor que los asientos ocupados';
  end if;

  update public.chofer
  set licencia = trim(p_license),
      updated_at = now()
  where id_chofer = v_chofer;

  update public.vehiculo
  set placa = upper(trim(p_plate)),
      id_linea = p_line,
      tipo_vehiculo = p_type,
      descripcion = trim(p_description),
      asientos_totales = p_seats,
      id_tipo_vehiculo = p_id_tipo,
      id_marca_vehiculo = p_id_marca,
      id_modelo_vehiculo = p_id_modelo,
      updated_at = now()
  where id_vehiculo = v_vehiculo;
end;
$$;

revoke all on function public.save_driver_vehicle(text, text, text, text, integer, integer, integer, integer, integer) from public, anon;
revoke all on function public.admin_save_driver_vehicle(uuid, text, text, text, text, integer, integer, integer, integer, integer) from public, anon;
grant execute on function public.save_driver_vehicle(text, text, text, text, integer, integer, integer, integer, integer) to authenticated;
grant execute on function public.admin_save_driver_vehicle(uuid, text, text, text, text, integer, integer, integer, integer, integer) to authenticated;

notify pgrst, 'reload schema';
