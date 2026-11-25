import 'package:latlong2/latlong.dart' as latlng;

class RutaGtfsLinea {
  const RutaGtfsLinea({required this.codigoRuta, required this.idLinea});

  final String codigoRuta;
  final int idLinea;
}

class VehiculoEnVivo {
  const VehiculoEnVivo({
    required this.idVehiculo,
    required this.idLinea,
    required this.posicion,
    required this.actualizadoEn,
    required this.activo,
    required this.ubicacionActiva,
  });

  final int idVehiculo;
  final int idLinea;
  final latlng.LatLng posicion;
  final DateTime actualizadoEn;
  final bool activo;
  final bool ubicacionActiva;
}

class PuntoControlEnVivo {
  const PuntoControlEnVivo({
    required this.idPuntoControl,
    required this.nombre,
    required this.posicion,
  });

  final int idPuntoControl;
  final String nombre;
  final latlng.LatLng posicion;
}

class EstadoMapaEnVivo {
  const EstadoMapaEnVivo({
    this.visible = false,
    this.vehiculos = const [],
    this.puntosControl = const [],
  });

  final bool visible;
  final List<VehiculoEnVivo> vehiculos;
  final List<PuntoControlEnVivo> puntosControl;
}

int? idLineaParaCodigoRuta(String codigoRuta, Iterable<RutaGtfsLinea> rutas) {
  final codigo = codigoRuta.trim();
  if (codigo.isEmpty) return null;
  for (final ruta in rutas) {
    if (ruta.codigoRuta.trim() == codigo) return ruta.idLinea;
  }
  return null;
}

List<VehiculoEnVivo> vehiculosParaMostrar(
  Iterable<VehiculoEnVivo> vehiculos, {
  required int idLinea,
  required DateTime ahora,
  required Duration frescura,
}) {
  final resultado = <VehiculoEnVivo>[];
  for (final vehiculo in vehiculos) {
    if (vehiculo.idLinea != idLinea) continue;
    if (!vehiculo.activo || !vehiculo.ubicacionActiva) continue;
    final edad = ahora.difference(vehiculo.actualizadoEn);
    if (edad < Duration.zero || edad > frescura) continue;
    resultado.add(vehiculo);
  }
  return List<VehiculoEnVivo>.unmodifiable(resultado);
}
