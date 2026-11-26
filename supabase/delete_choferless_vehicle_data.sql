begin;

delete from public.vehiculo
where id_vehiculo = 3
  and placa = 'TRUFI-003'
  and id_chofer is null
  and not exists (
    select 1
    from public.historial_vehiculo_registro h
    where h.id_vehiculo = 3
  )
  and not exists (
    select 1
    from public.historial_vehiculo_viaje h
    where h.id_vehiculo = 3
  )
  and not exists (
    select 1
    from public.pago p
    where p.id_vehiculo = 3
  )
  and not exists (
    select 1
    from public.vehiculo_live l
    where l.id_vehiculo = 3
  );

commit;
