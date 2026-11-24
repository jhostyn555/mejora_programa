import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class RutaAlternaStore {
  Future<List<Map<String, dynamic>>> fetchLineasConUbicacion();

  Future<int> createRutaConPuntos({
    required Map<String, dynamic> ruta,
    required List<Map<String, dynamic>> puntos,
  });
}

class SupabaseRutaAlternaStore implements RutaAlternaStore {
  SupabaseRutaAlternaStore(this._client);

  final SupabaseClient _client;

  @override
  Future<List<Map<String, dynamic>>> fetchLineasConUbicacion() async {
    final res = await _client
        .from('linea')
        .select(
          'id_linea, nombre_linea, origen_nombre, destino_nombre, '
          'latitud_origen, longitud_origen, latitud_destino, longitud_destino',
        )
        .order('nombre_linea');
    return (res as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  @override
  Future<int> createRutaConPuntos({
    required Map<String, dynamic> ruta,
    required List<Map<String, dynamic>> puntos,
  }) async {
    final result = await _client.rpc(
      'create_ruta_con_puntos',
      params: {'p_ruta': ruta, 'p_puntos': puntos},
    );
    if (result is int) return result;
    final parsed = int.tryParse('$result');
    if (parsed == null) {
      throw StateError(
        'La RPC create_ruta_con_puntos devolvió un id de ruta inválido: $result',
      );
    }
    return parsed;
  }
}
