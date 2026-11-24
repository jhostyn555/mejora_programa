-- Panel de chofer. Ejecutar después de fix_list_users_and_role_provisioning.sql.
begin;
alter table public.vehiculo
  add column tipo_vehiculo text check (tipo_vehiculo in ('Trufi', 'Micro', 'Coaster')),
  add column descripcion text check (length(descripcion) <= 500),
  add column asientos_totales integer check (asientos_totales between 1 and 100),
  add column asientos_ocupados integer not null default 0,
  add constraint vehiculo_ocupacion_valida check (
    asientos_ocupados >= 0 and
    ((asientos_totales is null and asientos_ocupados = 0) or asientos_ocupados <= asientos_totales)
  );

-- Toda modificación propia conserva al chofer como dueño y exige su rol vigente.
alter policy "vehiculo update self chofer" on public.vehiculo
  using ((public.is_chofer() and id_chofer = public.my_chofer_id()) or public.is_admin() or public.is_control())
  with check ((public.is_chofer() and id_chofer = public.my_chofer_id()) or public.is_admin() or public.is_control());

-- RPC acotada: el cliente no elige el propietario; licencia y vehículo se guardan juntos.
create or replace function public.save_driver_vehicle(
  p_license text, p_plate text, p_type text, p_description text, p_seats integer, p_line integer
) returns void language plpgsql security definer set search_path = '' as $$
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
    insert into public.vehiculo (placa, id_chofer, id_linea, tipo_vehiculo, descripcion, asientos_totales)
    values (upper(trim(p_plate)), driver_id, p_line, p_type, trim(p_description), p_seats);
  else
    if exists (select 1 from public.vehiculo where id_vehiculo = vehicle_id and asientos_ocupados > p_seats) then
      raise exception 'La capacidad no puede ser menor que los asientos ocupados';
    end if;
    update public.vehiculo set placa = upper(trim(p_plate)), id_linea = p_line,
      tipo_vehiculo = p_type, descripcion = trim(p_description), asientos_totales = p_seats,
      updated_at = now() where id_vehiculo = vehicle_id;
  end if;
end;
$$;
revoke all on function public.save_driver_vehicle(text,text,text,text,integer,integer) from public, anon;
grant execute on function public.save_driver_vehicle(text,text,text,text,integer,integer) to authenticated;

-- Incremento atómico: dos dispositivos no pueden perder un cambio de ocupación.
create or replace function public.change_driver_seats(p_delta integer)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null or not public.is_chofer() then
    raise exception 'Solo un chofer puede controlar sus asientos';
  end if;
  if p_delta is null or p_delta not in (-1, 1) then
    raise exception 'Solo se permite subir o bajar un pasajero';
  end if;
  update public.vehiculo set asientos_ocupados = asientos_ocupados + p_delta, updated_at = now()
    where id_vehiculo = (select id_vehiculo from public.vehiculo
      where id_chofer = public.my_chofer_id() order by id_vehiculo limit 1)
    and asientos_ocupados + p_delta between 0 and asientos_totales;
  if not found then
    raise exception 'No se puede cambiar la ocupación. Actualiza el panel y revisa la capacidad';
  end if;
end;
$$;
revoke all on function public.change_driver_seats(integer) from public, anon;
grant execute on function public.change_driver_seats(integer) to authenticated;

-- QR privado, un archivo por cuenta. La app usa enlaces temporales para mostrarlo.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('driver-payment-qr', 'driver-payment-qr', false, 5242880,
  array['image/png', 'image/jpeg', 'image/webp']);
create policy "driver qr read own" on storage.objects for select to authenticated
  using (bucket_id = 'driver-payment-qr' and name = auth.uid()::text || '/qr' and public.is_chofer());
create policy "driver qr insert own" on storage.objects for insert to authenticated
  with check (bucket_id = 'driver-payment-qr' and name = auth.uid()::text || '/qr' and public.is_chofer());
create policy "driver qr update own" on storage.objects for update to authenticated
  using (bucket_id = 'driver-payment-qr' and name = auth.uid()::text || '/qr' and public.is_chofer())
  with check (bucket_id = 'driver-payment-qr' and name = auth.uid()::text || '/qr' and public.is_chofer());
commit;
