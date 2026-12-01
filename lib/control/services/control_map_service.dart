// lib/control/services/control_map_service.dart
//
// Servicio de mapa para la Vista del Control.
//
// Extiende (sin modificar) TransitService con consultas específicas para
// el mapa: polylines de rutas, paradas, puntos de control e historial de
// viajes de las líneas gestionadas por el control.
//
// NO modifica lib/services/transit_service.dart. Usa el mismo SupabaseClient
// mediante Supabase.instance.client.

import 'package:supabase_flutter/supabase_flutter.dart';

/// Servicio de lectura para el mapa y el historial de la Vista del Control.
///
/// Todas las consultas respetan las políticas RLS definidas en
/// supabase/app_ready_migration.sql: lectura pública o autenticada para
/// ruta_linea, linea_parada y linea_punto_control; lectura para control/admin
/// en historial_vehiculo_viaje.
class ControlMapService {
  SupabaseClient get _client => Supabase.instance.client;

  /// Devuelve los puntos ordenados de todas las rutas asociadas a una línea.
  ///
  /// Tabla: ruta_linea (lectura pública para authenticated/anon).
  /// Campos: id_ruta_linea, id_ruta, id_linea, sentido, orden, punto_tipo,
  ///         nombre, latitud, longitud.
  ///
  /// Nota: devuelve TODAS las rutas de la línea mezcladas. Para dibujar
  /// rutas individuales (como hace el admin), usa [puntosDeRuta] en su lugar.
  Future<List<Map<String, dynamic>>> routePointsForLine(int idLinea) async {
    final rows = await _client
        .from('ruta_linea')
        .select()
        .eq('id_linea', idLinea)
        .order('sentido', ascending: true)
        .order('orden', ascending: true);
    return rows.map((r) => Map<String, dynamic>.from(r)).toList();
  }

  /// Devuelve la lista de rutas de una línea (metadata, sin puntos).
  ///
  /// Tabla: ruta. Cada fila trae:
  ///   id_ruta, id_linea, nombre_ruta, descripcion_trazado, activo.
  ///
  /// Replica `SupabaseRutaAlternaStore.fetchRutas` del admin pero filtrado
  /// por id_linea en lugar de traer todas.
  Future<List<Map<String, dynamic>>> rutasDeLinea(int idLinea) async {
    final rows = await _client
        .from('ruta')
        .select('id_ruta, id_linea, nombre_ruta, descripcion_trazado, activo')
        .eq('id_linea', idLinea)
        .order('id_ruta');
    return rows.map((r) => Map<String, dynamic>.from(r)).toList();
  }

  /// Devuelve los puntos de UNA ruta específica (filtrado por id_ruta).
  ///
  /// Tabla: ruta_linea. Replica `SupabaseRutaAlternaStore.fetchPuntosRuta`.
  /// Esto permite dibujar rutas individuales como hace el admin, en lugar
  /// de mezclar todas las rutas de una línea en una sola polyline.
  Future<List<Map<String, dynamic>>> puntosDeRuta(int idRuta) async {
    final rows = await _client
        .from('ruta_linea')
        .select(
          'id_ruta_linea, id_ruta, id_linea, sentido, orden, punto_tipo, '
          'nombre, latitud, longitud',
        )
        .eq('id_ruta', idRuta)
        .order('sentido')
        .order('orden');
    return rows.map((r) => Map<String, dynamic>.from(r)).toList();
  }

  /// Devuelve las paradas intermedias de una línea (tabla linea_parada).
  Future<List<Map<String, dynamic>>> stopsForLine(int idLinea) async {
    final rows = await _client
        .from('linea_parada')
        .select()
        .eq('id_linea', idLinea)
        .order('orden', ascending: true);
    return rows.map((r) => Map<String, dynamic>.from(r)).toList();
  }

  /// Devuelve los puntos de control (checkpoints) de una línea
  /// (tabla linea_punto_control).
  Future<List<Map<String, dynamic>>> checkpointsForLine(int idLinea) async {
    final rows = await _client
        .from('linea_punto_control')
        .select()
        .eq('id_linea', idLinea)
        .order('orden', ascending: true);
    return rows.map((r) => Map<String, dynamic>.from(r)).toList();
  }

  /// Devuelve el historial de viajes filtrado por una lista de choferes.
  ///
  /// Tabla: historial_vehiculo_viaje. La política RLS permite lectura a
  /// control/admin sobre cualquier viaje, así que el filtrado por choferes
  /// lo hacemos en cliente con inFilter.
  Future<List<Map<String, dynamic>>> tripHistoryForChoferes(
    List<int> choferIds, {
    int limit = 200,
  }) async {
    if (choferIds.isEmpty) return [];
    final rows = await _client
        .from('historial_vehiculo_viaje')
        .select()
        .inFilter('id_chofer', choferIds)
        .order('fecha_inicio', ascending: false)
        .limit(limit);
    return rows.map((r) => Map<String, dynamic>.from(r)).toList();
  }

  /// Devuelve el historial de viajes asociados a los choferes de una línea.
  ///
  /// Combina `choferesOfLine(idLinea)` de TransitService con
  /// `tripHistoryForChoferes(...)` de este servicio.
  /// Para evitar importar TransitService aquí (acoplamiento), espera que el
  /// caller le pase los choferIds ya filtrados.
  Future<List<Map<String, dynamic>>> tripHistoryForLine({
    required int idLinea,
    required List<int> choferIds,
    int limit = 200,
  }) {
    return tripHistoryForChoferes(choferIds, limit: limit);
  }
}
