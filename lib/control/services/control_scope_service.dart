// lib/control/services/control_scope_service.dart
//
// Alcance de datos para la Vista del Control.
//
// El subadministrador de control solo debe operar sobre la línea que tiene
// asignada (tabla `control.id_linea`). `TransitService.myManagedLines()` ya
// resuelve esa asignación vía la RPC `my_lines()`, pero `active_vehicles()` y
// `allChoferes()` devuelven datos de todas las líneas.
//
// Este servicio reutiliza los métodos existentes de TransitService y filtra en
// cliente para que Vehículos, Choferes, Calificaciones, Multas, Resumen y Mapa
// trabajen únicamente con la línea del control autenticado.
//
// No modifica lib/services/** ni supabase/**. No inventa tablas, columnas ni
// RPC: solo consume `my_lines`, `active_vehicles` y las consultas de choferes ya
// existentes.

import '../../services/transit_service.dart';

class ControlScopeService {
  ControlScopeService({TransitService? transit})
      : _transit = transit ?? TransitService();

  final TransitService _transit;

  /// IDs de las líneas gestionadas por el control autenticado.
  Future<Set<int>> managedLineIds() async {
    final lines = await _transit.myManagedLines();
    final ids = <int>{};
    for (final l in lines) {
      final id = _toInt(l['id_linea']);
      if (id != null) ids.add(id);
    }
    return ids;
  }

  /// Vehículos activos restringidos a las líneas gestionadas.
  Future<List<Map<String, dynamic>>> activeVehicles() async {
    final ids = await managedLineIds();
    if (ids.isEmpty) return const [];
    final all = await _transit.activeVehicles();
    return all
        .where((v) => ids.contains(_toInt(v['id_linea'])))
        .toList();
  }

  /// Choferes (con datos de persona) de las líneas gestionadas, sin duplicados.
  Future<List<Map<String, dynamic>>> choferes() async {
    final ids = await managedLineIds();
    if (ids.isEmpty) return const [];

    final seen = <int>{};
    final result = <Map<String, dynamic>>[];
    for (final id in ids) {
      List<Map<String, dynamic>> chs;
      try {
        chs = await _transit.choferesOfLine(id);
      } catch (_) {
        continue;
      }
      for (final c in chs) {
        final cid = _toInt(c['id_chofer']);
        if (cid != null && seen.add(cid)) {
          result.add(c);
        }
      }
    }
    return result;
  }

  int? _toInt(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    return int.tryParse(v.toString());
  }
}
