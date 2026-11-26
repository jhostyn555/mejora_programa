import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' as latlng;
import 'package:trufi/live_map/live_map_layer.dart';
import 'package:trufi/live_map/live_map_state.dart';

void main() {
  final ahora = DateTime.now();

  test(
    'construye marcadores de vehiculo y control con cache por fotograma',
    () {
      final estado = EstadoMapaEnVivo(
        visible: true,
        vehiculos: [
          VehiculoEnVivo(
            idVehiculo: 12,
            idLinea: 7,
            posicion: const latlng.LatLng(-17.4, -66.2),
            actualizadoEn: ahora,
            activo: true,
            ubicacionActiva: true,
          ),
        ],
        puntosControl: const [
          PuntoControlEnVivo(
            idPuntoControl: 34,
            nombre: 'Control',
            posicion: latlng.LatLng(-17.41, -66.21),
          ),
        ],
      );

      final capa = construirCapaMapaEnVivo(estado: estado, fotograma: 2);

      expect(capa.id, 'mapa-en-vivo');
      expect(capa.markers, hasLength(2));
      expect(capa.markers.first.id, 'vehiculo-en-vivo-12');
      expect(capa.markers.first.imageCacheKey, contains('2'));
      expect(capa.markers.last.id, 'punto-control-en-vivo-34');
    },
  );

  test('no construye marcadores cuando la linea no es visible', () {
    final capa = construirCapaMapaEnVivo(
      estado: const EstadoMapaEnVivo(visible: false),
      fotograma: 0,
    );

    expect(capa.markers, isEmpty);
  });
}
