import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/live_map/live_map_source.dart';

void main() {
  test('convierte filas de vehiculo_live a modelo', () {
    final vehiculo = vehiculoEnVivoDeRow({
      'id_vehiculo': '12',
      'id_linea': 7,
      'latitud': '-17.4',
      'longitud': -66.2,
      'updated_at': '2026-11-25T12:00:00Z',
      'activo': true,
      'ubicacion_activa': true,
    });

    expect(vehiculo, isNotNull);
    expect(vehiculo!.idVehiculo, 12);
    expect(vehiculo.idLinea, 7);
    expect(vehiculo.posicion.latitude, -17.4);
    expect(vehiculo.actualizadoEn.toUtc(), DateTime.utc(2026, 11, 25, 12));
  });

  test('rechaza filas incompletas o coordenadas invalidas', () {
    expect(vehiculoEnVivoDeRow({'id_vehiculo': 1, 'id_linea': 7}), isNull);
    expect(
      vehiculoEnVivoDeRow({
        'id_vehiculo': 1,
        'id_linea': 7,
        'latitud': 91,
        'longitud': 0,
        'updated_at': DateTime.now().toIso8601String(),
        'activo': true,
        'ubicacion_activa': true,
      }),
      isNull,
    );
  });

  test('convierte puntos de control y mapeos GTFS', () {
    final punto = puntoControlEnVivoDeRow({
      'id_punto_control': 3,
      'nombre': 'Parada',
      'latitud': -17.4,
      'longitud': -66.2,
    });
    final ruta = rutaGtfsLineaDeRow({'codigo_ruta': '4204592', 'id_linea': 7});

    expect(punto?.idPuntoControl, 3);
    expect(punto?.nombre, 'Parada');
    expect(ruta?.codigoRuta, '4204592');
    expect(ruta?.idLinea, 7);
    expect(rutaGtfsLineaDeRow({'codigo_ruta': '', 'id_linea': 7}), isNull);
  });
}
