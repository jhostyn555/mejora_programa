// lib/control/widgets/route_polyline_builder.dart
//
// Construye polylines para flutter_map a partir de los puntos devueltos
// por ControlMapService.routePoints() (tabla ruta_linea).

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

/// Convierte una lista de puntos (Map) en una lista de LatLng ordenada.
///
/// Cada punto debe traer `latitud`, `longitud`, `orden` y opcionalmente
/// `sentido` y `punto_tipo`.
///
/// Filtra explicitamente NaN, Infinity y coordenadas fuera del rango valido
/// (lat en [-90, 90], lng en [-180, 180]). Esto evita el assertion error
/// "Infinite loop going beyond 30 for world width" de flutter_map cuando
/// alguna fila de ruta_linea tiene latitud/longitud NULL que Supabase
/// convierte a NaN al decodificar el JSON.
List<LatLng> pointsToLatLng(List<Map<String, dynamic>> rows) {
  final parsed = <_OrderedPoint>[];
  for (final r in rows) {
    final lat = _toDouble(r['latitud']);
    final lng = _toDouble(r['longitud']);
    if (lat == null || lng == null) continue;
    // Filtro critico: NaN e Infinity hacen que flutter_map entre en loop.
    if (!lat.isFinite || !lng.isFinite) continue;
    // Filtro de rango valido (WGS84).
    if (lat < -90 || lat > 90) continue;
    if (lng < -180 || lng > 180) continue;
    parsed.add(_OrderedPoint(
      lat: lat,
      lng: lng,
      orden: (r['orden'] is int)
          ? r['orden'] as int
          : int.tryParse('${r['orden']}') ?? 0,
      sentido: (r['sentido'] as String?) ?? 'ida',
    ));
  }
  parsed.sort((a, b) {
    final s = a.sentido.compareTo(b.sentido);
    if (s != 0) return s;
    return a.orden.compareTo(b.orden);
  });
  return parsed.map((e) => LatLng(e.lat, e.lng)).toList();
}

/// Construye polylines separadas por sentido (ida / vuelta).
/// Devuelve una lista de Polyline lista para PolylineLayer.
List<Polyline> buildRoutePolylines(List<Map<String, dynamic>> rows) {
  final bySentido = <String, List<Map<String, dynamic>>>{};
  for (final r in rows) {
    final s = (r['sentido'] as String?) ?? 'ida';
    bySentido.putIfAbsent(s, () => []).add(r);
  }

  final polylines = <Polyline>[];
  bySentido.forEach((sentido, list) {
    final pts = pointsToLatLng(list);
    if (pts.isEmpty) return;
    polylines.add(Polyline(
      points: pts,
      color: sentido == 'ida'
          ? const Color(0xFF1565C0)
          : const Color(0xFFEF6C00),
      strokeWidth: 4.0,
      borderColor: Colors.white,
      borderStrokeWidth: 1.0,
    ));
  });
  return polylines;
}

double? _toDouble(dynamic v) {
  if (v == null) return null;
  if (v is double) return v;
  if (v is int) return v.toDouble();
  // double.tryParse devuelve null para strings no numericos,
  // pero para el string "NaN" devuelve double.nan. Lo filtramos.
  final parsed = double.tryParse(v.toString());
  if (parsed != null && !parsed.isFinite) return null;
  return parsed;
}

class _OrderedPoint {
  _OrderedPoint({
    required this.lat,
    required this.lng,
    required this.orden,
    required this.sentido,
  });
  final double lat;
  final double lng;
  final int orden;
  final String sentido;
}
