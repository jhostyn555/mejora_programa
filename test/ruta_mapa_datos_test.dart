import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' as latlng;
import 'package:trufi/admin/parada.dart';
import 'package:trufi/admin/ruta_mapa_datos.dart';
import 'package:trufi/admin/ruta_preview.dart';

void main() {
  RutaPreview preview({
    double? latitudOrigen = -17.3734399,
    double? longitudOrigen = -66.143066,
    double? latitudDestino = -17.391853,
    double? longitudDestino = -66.2194095,
    List<ParadaInput>? paradas,
  }) {
    return construirRutaPreview(
      nombreLinea: 'MiniBus 270',
      origenNombre: 'Plaza Tarija',
      destinoNombre: 'Avenida Pantaleón Dalence',
      latitudOrigen: latitudOrigen,
      longitudOrigen: longitudOrigen,
      latitudDestino: latitudDestino,
      longitudDestino: longitudDestino,
      paradas:
          paradas ??
          const [
            ParadaInput(nombre: 'Parada A', latitud: -17.38, longitud: -66.16),
            ParadaInput(nombre: 'Parada B', latitud: -17.39, longitud: -66.20),
          ],
    );
  }

  List<latlng.LatLng> posiciones(String id, RutaMapaDatos datos) =>
      datos.layer.lines.firstWhere((linea) => linea.id == id).position;

  group('construirDatosMapaRuta', () {
    test(' dibuja ida y vuelta invertida sobre las mismas coordenadas', () {
      final datos = construirDatosMapaRuta(preview());

      expect(datos.cantidadPuntos, 4);
      expect(datos.layer.lines, hasLength(2));
      expect(posiciones('ruta-preview-ida', datos), [
        const latlng.LatLng(-17.3734399, -66.143066),
        const latlng.LatLng(-17.38, -66.16),
        const latlng.LatLng(-17.39, -66.20),
        const latlng.LatLng(-17.391853, -66.2194095),
      ]);
      expect(
        posiciones('ruta-preview-vuelta', datos),
        posiciones('ruta-preview-ida', datos).reversed.toList(),
      );
    });

    test(' diferencia ida y vuelta con estilos distintos', () {
      final datos = construirDatosMapaRuta(preview());
      final ida = datos.layer.lines.firstWhere(
        (linea) => linea.id == 'ruta-preview-ida',
      );
      final vuelta = datos.layer.lines.firstWhere(
        (linea) => linea.id == 'ruta-preview-vuelta',
      );

      expect(ida.activeDots, isFalse);
      expect(vuelta.activeDots, isTrue);
      expect(ida.color, isNot(vuelta.color));
    });

    test(' muestra un marcador por cada punto válido', () {
      final datos = construirDatosMapaRuta(preview());

      expect(datos.layer.markers, hasLength(4));
      expect(
        datos.layer.markers.map((marcador) => marcador.imageCacheKey).toList(),
        [
          'ruta_marcador_circulo_v2',
          'ruta_marcador_circulo_v2',
          'ruta_marcador_circulo_v2',
          'ruta_marcador_destino_v1',
        ],
      );
      expect(datos.layer.markers.map((marcador) => marcador.id).toSet(), {
        'ruta-punto-0',
        'ruta-punto-1',
        'ruta-punto-2',
        'ruta-punto-3',
      });
    });

    test(' muestra todas las paradas aunque compartan la coordenada del destino', () {
      final datos = construirDatosMapaRuta(
        preview(
          paradas: const [
            ParadaInput(
              nombre: 'Terminal',
              latitud: -17.391853,
              longitud: -66.2194095,
            ),
          ],
        ),
      );

      expect(datos.cantidadPuntos, 3);
      expect(datos.layer.markers, hasLength(3));
      final destino = datos.layer.markers.last;
      expect((destino.widget as Icon).color, const Color(0xFFE53935));
      expect(destino.alignment, Alignment.topCenter);
    });

    test(' muestra todas las paradas aunque compartan coordenada entre sí', () {
      final datos = construirDatosMapaRuta(
        preview(
          paradas: const [
            ParadaInput(nombre: 'A', latitud: -17.38, longitud: -66.16),
            ParadaInput(nombre: 'B', latitud: -17.38, longitud: -66.16),
          ],
        ),
      );

      expect(datos.cantidadPuntos, 4);
      expect(datos.layer.markers, hasLength(4));
      expect(datos.layer.markers.map((marcador) => marcador.id).toList(), [
        'ruta-punto-0',
        'ruta-punto-1',
        'ruta-punto-2',
        'ruta-punto-3',
      ]);
    });

    test(' usa círculos blancos pequeños en ida y pin rojo en el destino', () {
      final datos = construirDatosMapaRuta(preview());
      final marcadores = datos.layer.markers;

      final circuloOrigen = marcadores[0].widget as Container;
      final circuloParada = marcadores[1].widget as Container;
      final decoracionOrigen = circuloOrigen.decoration as BoxDecoration;
      final decoracionParada = circuloParada.decoration as BoxDecoration;
      expect(decoracionOrigen.shape, BoxShape.circle);
      expect(decoracionOrigen.color, Colors.white);
      expect(
        circuloOrigen.constraints,
        const BoxConstraints.tightFor(width: 12, height: 12),
      );
      expect(decoracionParada.shape, BoxShape.circle);
      expect(decoracionParada.color, Colors.white);
      expect(
        circuloParada.constraints,
        const BoxConstraints.tightFor(width: 12, height: 12),
      );

      final destino = marcadores.last.widget as Icon;
      expect(destino.icon, Icons.place_rounded);
      expect(destino.color, const Color(0xFFE53935));
      expect(marcadores.last.alignment, Alignment.topCenter);
      expect(
        marcadores.map((marcador) => marcador.widget).whereType<Icon>(),
        hasLength(1),
      );
    });

    test(' omite extremos sin coordenadas', () {
      final datos = construirDatosMapaRuta(
        preview(latitudOrigen: null, longitudOrigen: null),
      );

      expect(datos.cantidadPuntos, 3);
      expect(
        posiciones('ruta-preview-ida', datos).first,
        const latlng.LatLng(-17.38, -66.16),
      );
    });

    test(' no crea líneas cuando hay menos de dos coordenadas válidas', () {
      final datos = construirDatosMapaRuta(
        preview(
          latitudOrigen: null,
          longitudOrigen: null,
          latitudDestino: null,
          longitudDestino: null,
          paradas: const [
            ParadaInput(nombre: 'Única', latitud: -17.38, longitud: -66.16),
          ],
        ),
      );

      expect(datos.cantidadPuntos, 1);
      expect(datos.layer.lines, isEmpty);
      expect(datos.layer.markers, hasLength(1));
    });

    test(' centra el mapa en el promedio de las coordenadas válidas', () {
      final datos = construirDatosMapaRuta(preview());
      final camera = datos.camera;

      expect(camera.target.latitude, closeTo(-17.383823225, 1e-9));
      expect(camera.target.longitude, closeTo(-66.180618875, 1e-9));
      expect(camera.zoom, zoomInicialMapaRuta);
    });
  });
}
