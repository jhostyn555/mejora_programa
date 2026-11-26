// lib/control/utils/map_constants.dart
//
// Constantes del mapa para la Vista del Control.
// Cochabamba, Bolivia — centro aproximado de la ciudad.

import 'package:latlong2/latlong.dart';

/// Coordenadas por defecto del mapa de control (centro de Cochabamba).
class MapConstants {
  MapConstants._();

  /// Centro de Cochabamba (Plaza 14 de Septiembre).
  static const LatLng initialCenter = LatLng(-17.3935, -66.1570);

  /// Zoom inicial: muestra toda la zona urbana.
  static const double initialZoom = 13.0;

  /// Zoom mínimo permitido.
  static const double minZoom = 10.0;

  /// Zoom máximo permitido.
  static const double maxZoom = 19.0;

  /// URL de tiles de OpenStreetMap (gratis, sin API key).
  static const String osmUrlTemplate =
      'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png';

  /// Subdominios de OSM para repartir carga.
  static const List<String> osmSubdomains = ['a', 'b', 'c'];

  /// Identificador de la app para OSM (buena práctica).
  static const String userAgentPackageName = 'com.trufi.cbba.mejora_programa';

  /// Radio (en metros) por debajo del cual un vehículo se considera "cerca"
  /// de un punto de control.
  static const double nearCheckpointRadiusMeters = 80.0;

  /// Intervalo mínimo entre actualizaciones visuales del mapa (ms).
  static const int mapThrottleMs = 500;
}
