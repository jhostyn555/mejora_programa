// lib/control/services/calificacion_service.dart
//
// Servicio de calificaciones de choferes.
// Permite al personal de Control crear, listar y consultar promedios.
//
// Requiere haber ejecutado supabase/create_calificacion_chofer.sql primero.

import 'package:supabase_flutter/supabase_flutter.dart';

class CalificacionService {
  SupabaseClient get _client => Supabase.instance.client;

  /// Lista las calificaciones emitidas por el control autenticado.
  Future<List<Map<String, dynamic>>> misCalificaciones() async {
    final controlId = await _myControlId();
    if (controlId == null) return [];
    final rows = await _client
        .from('calificacion_chofer')
        .select()
        .eq('id_control', controlId)
        .order('fecha_hora', ascending: false);
    return rows.map((r) => Map<String, dynamic>.from(r)).toList();
  }

  /// Lista todas las calificaciones de un chofer especifico.
  Future<List<Map<String, dynamic>>> calificacionesDeChofer(int idChofer) async {
    final rows = await _client
        .from('calificacion_chofer')
        .select()
        .eq('id_chofer', idChofer)
        .order('fecha_hora', ascending: false);
    return rows.map((r) => Map<String, dynamic>.from(r)).toList();
  }

  /// Crea una nueva calificacion.
  /// Retorna el id_calificacion o null si fallo.
  Future<int?> crearCalificacion({
    required int choferId,
    required int estrellas,
    String? comentario,
  }) async {
    final controlId = await _myControlId();
    if (controlId == null) {
      throw StateError('Solo el rol control puede crear calificaciones.');
    }
    if (estrellas < 1 || estrellas > 5) {
      throw ArgumentError('Las estrellas deben estar entre 1 y 5.');
    }
    final response = await _client
        .from('calificacion_chofer')
        .insert({
          'id_chofer': choferId,
          'id_control': controlId,
          'estrellas': estrellas,
          'comentario': comentario?.trim().isEmpty == true ? null : comentario?.trim(),
          'fecha_hora': DateTime.now().toUtc().toIso8601String(),
        })
        .select('id_calificacion')
        .limit(1);
    if (response.isEmpty) return null;
    final id = response.first['id_calificacion'];
    return id is int ? id : int.tryParse('$id');
  }

  /// Devuelve el promedio de estrellas (0-5) de un chofer via RPC.
  /// Si no tiene calificaciones, devuelve 0.0.
  Future<double> promedioChofer(int idChofer) async {
    final result = await _client.rpc(
      'chofer_promedio_calificacion',
      params: {'p_id_chofer': idChofer},
    );
    if (result == null) return 0.0;
    final v = (result is num) ? result.toDouble() : double.tryParse('$result') ?? 0.0;
    return v;
  }

  /// Devuelve el total de calificaciones de un chofer via RPC.
  Future<int> totalChofer(int idChofer) async {
    final result = await _client.rpc(
      'chofer_total_calificaciones',
      params: {'p_id_chofer': idChofer},
    );
    if (result == null) return 0;
    return (result is int) ? result : int.tryParse('$result') ?? 0;
  }

  /// Devuelve un mapa id_chofer -> promedio para una lista de choferes.
  /// Consulta eficiente: un RPC por chofer. Para listas grandes podria
  /// optimizarse con una sola consulta agregada, pero esto es suficiente.
  Future<Map<int, double>> promediosChoferes(List<int> choferIds) async {
    final result = <int, double>{};
    for (final id in choferIds) {
      try {
        result[id] = await promedioChofer(id);
      } catch (_) {
        result[id] = 0.0;
      }
    }
    return result;
  }

  Future<int?> _myControlId() async {
    final v = await _client.rpc('my_control_id');
    return v is int ? v : int.tryParse('$v');
  }
}
