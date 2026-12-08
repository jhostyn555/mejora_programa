// lib/control/services/tarifa_service.dart
//
// Servicio de lectura de tarifas para la Vista del Control.
//
// La tabla `tarifa` ya existe en Supabase (ver supabase/create_tarifa_table.sql).
// El Control puede LEER las tarifas activas pero NO editarlas (solo admin).
// Replicamos el metodo getTarifas() del AdminService sin modificarlo.

import 'package:supabase_flutter/supabase_flutter.dart';

class TarifaService {
  SupabaseClient get _client => Supabase.instance.client;

  /// Devuelve todas las tarifas activas, ordenadas por tipo.
  /// Replica AdminService.getTarifas() pero filtrando solo activas.
  Future<List<Map<String, dynamic>>> tarifasActivas() async {
    final rows = await _client
        .from('tarifa')
        .select('id_tarifa, tipo, monto, descripcion, activo, updated_at')
        .eq('activo', true)
        .order('tipo');
    return rows.map((r) => Map<String, dynamic>.from(r)).toList();
  }

  /// Devuelve la tarifa normal (la que se cobra por defecto).
  /// Si no existe, devuelve null.
  Future<Map<String, dynamic>?> tarifaNormal() async {
    final rows = await _client
        .from('tarifa')
        .select()
        .eq('activo', true)
        .eq('tipo', 'normal')
        .limit(1);
    if (rows.isEmpty) return null;
    return Map<String, dynamic>.from(rows.first);
  }
}
