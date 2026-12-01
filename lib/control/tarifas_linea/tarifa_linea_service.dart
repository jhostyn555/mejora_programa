import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:trufi/control/tarifas_linea/tarifa_distancia_modelo.dart';
import 'package:trufi/control/tarifas_linea/tarifa_linea_modelo.dart';
import 'package:trufi/control/tarifas_linea/tarifa_linea_repositorio.dart';

class SupabaseTarifasPorLineaRepositorio implements TarifasPorLineaRepositorio {
  SupabaseTarifasPorLineaRepositorio({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  @override
  Future<List<TarifaGlobal>> obtenerTarifasGlobales() async {
    final respuesta = await _client
        .from('tarifa')
        .select(
          'id_tarifa, tipo, monto, descripcion, activo, updated_at, '
          'por_distancia, modo_distancia, precio_por_km, precio_ida, '
          'precio_vuelta',
        )
        .order('tipo');
    return _filas(respuesta).map(TarifaGlobal.fromRow).toList();
  }

  @override
  Future<List<LineaTarifa>> obtenerLineas() async {
    final respuesta = await _client
        .from('linea')
        .select(
          'id_linea, nombre_linea, origen_nombre, destino_nombre, '
          'latitud_origen, longitud_origen, latitud_destino, longitud_destino',
        )
        .order('nombre_linea');
    return _filas(respuesta).map(LineaTarifa.fromRow).toList();
  }

  @override
  Future<List<TarifaLineaOverride>> obtenerSobrescrituras({
    int? idLinea,
  }) async {
    var consulta = _client
        .from('tarifa_linea')
        .select('id_linea, tipo, monto, descripcion, updated_at');
    if (idLinea != null) {
      consulta = consulta.eq('id_linea', idLinea);
    }
    final respuesta = await consulta;
    return _filas(respuesta).map(TarifaLineaOverride.fromRow).toList();
  }

  @override
  Future<List<ConfigTarifaDistanciaLinea>>
  obtenerConfiguracionesDistancia() async {
    final respuesta = await _client.from('tarifa_linea_distancia').select();
    return _filas(respuesta).map(ConfigTarifaDistanciaLinea.fromRow).toList();
  }

  @override
  Future<void> guardarCambios({
    required int idLinea,
    required List<TarifaLineaCambio> cambios,
    required List<String> tiposRestablecer,
    ConfigTarifaDistanciaLinea? distancia,
  }) async {
    final ahora = DateTime.now().toUtc().toIso8601String();

    if (cambios.isNotEmpty) {
      final filas = cambios
          .map(
            (cambio) => {
              'id_linea': idLinea,
              'tipo': cambio.tipo,
              'monto': cambio.monto,
              'updated_at': ahora,
            },
          )
          .toList();
      await _client
          .from('tarifa_linea')
          .upsert(filas, onConflict: 'id_linea,tipo');
    }

    if (tiposRestablecer.isNotEmpty) {
      await _client
          .from('tarifa_linea')
          .delete()
          .eq('id_linea', idLinea)
          .inFilter('tipo', tiposRestablecer);
    }

    if (distancia != null) {
      await _client.from('tarifa_linea_distancia').upsert({
        ...distancia.copyWith(idLinea: idLinea).toRow(updatedAt: ahora),
      }, onConflict: 'id_linea');
    }
  }

  List<Map<String, dynamic>> _filas(dynamic respuesta) {
    if (respuesta is! List) return const [];
    return respuesta
        .map((fila) => Map<String, dynamic>.from(fila as Map))
        .toList();
  }
}
