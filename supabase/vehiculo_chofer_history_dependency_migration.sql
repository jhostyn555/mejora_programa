begin;

alter table public.vehiculo
  drop constraint if exists vehiculo_id_chofer_fkey;

alter table public.vehiculo
  add constraint vehiculo_id_chofer_fkey
  foreign key (id_chofer) references public.chofer(id_chofer)
  on delete restrict;

alter table public.historial_vehiculo_registro
  alter column id_vehiculo drop not null;

alter table public.historial_vehiculo_registro
  drop constraint if exists historial_vehiculo_registro_id_vehiculo_fkey;

alter table public.historial_vehiculo_registro
  add constraint historial_vehiculo_registro_id_vehiculo_fkey
  foreign key (id_vehiculo) references public.vehiculo(id_vehiculo)
  on delete set null;

alter table public.historial_vehiculo_registro
  drop constraint if exists historial_vehiculo_registro_id_chofer_fkey;

alter table public.historial_vehiculo_registro
  add constraint historial_vehiculo_registro_id_chofer_fkey
  foreign key (id_chofer) references public.chofer(id_chofer)
  on delete set null;

create index if not exists historial_vehiculo_registro_id_chofer_idx
  on public.historial_vehiculo_registro (id_chofer);

notify pgrst, 'reload schema';

commit;
