import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' as latlng;
import 'package:trufi/live_map/live_map_state.dart';

void main() {
  final ahora = DateTime.utc(2026, 11, 25, 12);

  test('resuelve el id de línea por codigo_ruta GTFS', () {
    final rutas = [
      const RutaGtfsLinea(codigoRuta: '4204592', idLinea: 7),
      const RutaGtfsLinea(codigoRuta: '4480208', idLinea: 117),
    ];

    expect(idLineaParaCodigoRuta(' 4204592 ', rutas), 7);
    expect(idLineaParaCodigoRuta('9999999', rutas), isNull);
  });

  test('filtra vehiculos ajenos, inactivos y con ubicacion vencida', () {
    final vehiculos = [
      VehiculoEnVivo(
        idVehiculo: 1,
        idLinea: 7,
        posicion: const latlng.LatLng(-17.4, -66.2),
        actualizadoEn: ahora,
        activo: true,
        ubicacionActiva: true,
      ),
      VehiculoEnVivo(
        idVehiculo: 2,
        idLinea: 8,
        posicion: const latlng.LatLng(-17.4, -66.2),
        actualizadoEn: ahora,
        activo: true,
        ubicacionActiva: true,
      ),
      VehiculoEnVivo(
        idVehiculo: 3,
        idLinea: 7,
        posicion: const latlng.LatLng(-17.4, -66.2),
        actualizadoEn: ahora.subtract(const Duration(minutes: 3)),
        activo: true,
        ubicacionActiva: true,
      ),
      VehiculoEnVivo(
        idVehiculo: 4,
        idLinea: 7,
        posicion: const latlng.LatLng(-17.4, -66.2),
        actualizadoEn: ahora,
        activo: false,
        ubicacionActiva: true,
      ),
      VehiculoEnVivo(
        idVehiculo: 5,
        idLinea: 7,
        posicion: const latlng.LatLng(-17.4, -66.2),
        actualizadoEn: ahora,
        activo: true,
        ubicacionActiva: false,
      ),
    ];

    final visibles = vehiculosParaMostrar(
      vehiculos,
      idLinea: 7,
      ahora: ahora,
      frescura: const Duration(minutes: 2),
    );

    expect(visibles.map((v) => v.idVehiculo), [1]);
  });
}
