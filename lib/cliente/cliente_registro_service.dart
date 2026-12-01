import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/supabase_config.dart';
import '../control/tarifas_linea/tarifa_distancia_modelo.dart';
import '../control/tarifas_linea/tarifa_linea_modelo.dart';
import 'pago_datos.dart';
import 'ruta_pago_datos.dart';
import 'tarifa_pago_datos.dart';

abstract class ClientePagoDataSource {
  Future<List<Map<String, dynamic>>> lineasDisponibles();

  Future<void> registrarPago({
    required int idLinea,
    required MetodoPago metodo,
    int? idVehiculo,
    double monto = 0,
  });

  Future<RutaPagoDetalle?> rutaDeLinea(int idLinea, {bool esVuelta = false});
}

/// Registros que el cliente realiza desde la vista de rutas y desde el
/// flujo de métodos de pago.
class ClienteRegistroService implements ClientePagoDataSource {
  ClienteRegistroService({SupabaseClient? client}) : _clientOverride = client;

  final SupabaseClient? _clientOverride;
  SupabaseClient get _client => _clientOverride ?? Supabase.instance.client;

  void _requireConfig() {
    if (!isSupabaseInitialized) {
      if (supabaseInitWarning != null) throw StateError(supabaseInitWarning!);
      if (!isSupabaseConfigured) {
        throw StateError(supabaseMissingConfigMessage);
      }
      throw StateError('Supabase no fue inicializado.');
    }
  }

  @override
  Future<List<Map<String, dynamic>>> lineasDisponibles() async {
    _requireConfig();
    final filas = await _client
        .from('linea')
        .select('id_linea, nombre_linea')
        .order('nombre_linea');
    return filas
        .map((f) => Map<String, dynamic>.from(f as Map))
        .where(esLineaValida)
        .toList(growable: false);
  }

  Future<void> registrarLinea(int idLinea) async {
    _requireConfig();
    if (idLinea <= 0) throw ArgumentError('Selecciona una línea válida');
    final idCliente = await _miClienteId();
    if (idCliente == null) {
      throw StateError('No se encontró el cliente asociado a la cuenta.');
    }
    await _client.from('cliente_linea_registro').insert({
      'id_cliente': idCliente,
      'id_linea': idLinea,
    });
  }

  @override
  Future<void> registrarPago({
    required int idLinea,
    required MetodoPago metodo,
    int? idVehiculo,
    double monto = 0,
  }) async {
    _requireConfig();
    if (idLinea <= 0) throw ArgumentError('Selecciona una línea válida');
    if (monto < 0) throw ArgumentError('El monto no puede ser negativo');
    final idCliente = await _miClienteId();
    if (idCliente == null) {
      throw StateError('No se encontró el cliente asociado a la cuenta.');
    }
    await _client.from('cliente_pago').insert({
      'id_cliente': idCliente,
      'id_linea': idLinea,
      if (idVehiculo != null && idVehiculo > 0) 'id_vehiculo': idVehiculo,
      'metodo': metodoPagoDb(metodo),
      'monto': monto,
    });
  }

  @override
  Future<RutaPagoDetalle?> rutaDeLinea(
    int idLinea, {
    bool esVuelta = false,
  }) async {
    _requireConfig();
    if (idLinea <= 0) throw ArgumentError('Selecciona una línea válida');

    final lineaFila = await _client
        .from('linea')
        .select(
          'id_linea, nombre_linea, origen_nombre, destino_nombre, '
          'latitud_origen, longitud_origen, latitud_destino, longitud_destino',
        )
        .eq('id_linea', idLinea)
        .maybeSingle();
    if (lineaFila == null) return null;
    final linea = Map<String, dynamic>.from(lineaFila as Map);

    final rutas = await _client
        .from('ruta')
        .select('id_ruta, nombre_ruta, descripcion_trazado, activo')
        .eq('id_linea', idLinea)
        .order('id_ruta')
        .limit(1);
    Map<String, dynamic>? ruta;
    List<Map<String, dynamic>> puntos = const [];
    if (rutas.isNotEmpty) {
      final filaRuta = Map<String, dynamic>.from(rutas.first as Map);
      ruta = filaRuta;
      final valorIdRuta = filaRuta['id_ruta'];
      final idRuta = valorIdRuta is int
          ? valorIdRuta
          : valorIdRuta is num
          ? valorIdRuta.toInt()
          : int.tryParse('$valorIdRuta');
      if (idRuta != null) {
        final filasPuntos = await _client
            .from('ruta_linea')
            .select('sentido, orden, punto_tipo, nombre, latitud, longitud')
            .eq('id_ruta', idRuta)
            .order('sentido')
            .order('orden');
        puntos = filasPuntos
            .map((p) => Map<String, dynamic>.from(p as Map))
            .toList(growable: false);
      }
    }

    final filasParadas = await _client
        .from('linea_parada')
        .select('nombre, latitud, longitud, orden')
        .eq('id_linea', idLinea)
        .order('orden');
    final paradas = filasParadas
        .map((p) => Map<String, dynamic>.from(p as Map))
        .toList(growable: false);

    final detalle = construirRutaPagoDetalle(
      linea: linea,
      ruta: ruta,
      puntos: puntos,
      paradas: paradas,
    );
    if (detalle == null) return null;

    final tarifa = await _tarifaDeLinea(
      idLinea,
      esVuelta: esVuelta,
      distanciaRutaKm: detalle.distanciaKm,
    );
    return detalle.copyWith(tarifa: tarifa);
  }

  Future<TarifaViaje?> _tarifaDeLinea(
    int idLinea, {
    required bool esVuelta,
    double? distanciaRutaKm,
  }) async {
    final filasTarifas = await _client
        .from('tarifa')
        .select(
          'id_tarifa, tipo, monto, descripcion, activo, updated_at, '
          'por_distancia, modo_distancia, precio_por_km, precio_ida, '
          'precio_vuelta',
        )
        .eq('activo', true)
        .order('id_tarifa');
    if (filasTarifas.isEmpty) return null;

    final filasOverrides = await _client
        .from('tarifa_linea')
        .select('id_linea, tipo, monto, descripcion, updated_at')
        .eq('id_linea', idLinea);

    final filaConfiguracion = await _client
        .from('tarifa_linea_distancia')
        .select(
          'id_linea, por_distancia, modo_distancia, precio_por_km, '
          'precio_ida, precio_vuelta, latitud_origen, longitud_origen, '
          'latitud_destino, longitud_destino, distancia_ida_km, '
          'distancia_vuelta_km',
        )
        .eq('id_linea', idLinea)
        .maybeSingle();

    return calcularTarifaViaje(
      globales: filasTarifas
          .map((fila) => TarifaGlobal.fromRow(Map<String, dynamic>.from(fila)))
          .toList(growable: false),
      overrides: filasOverrides
          .map(
            (fila) =>
                TarifaLineaOverride.fromRow(Map<String, dynamic>.from(fila)),
          )
          .toList(growable: false),
      idLinea: idLinea,
      configuracionLinea: filaConfiguracion == null
          ? null
          : ConfigTarifaDistanciaLinea.fromRow(
              Map<String, dynamic>.from(filaConfiguracion),
            ),
      distanciaRutaKm: distanciaRutaKm,
      esVuelta: esVuelta,
    );
  }

  Future<int?> _miClienteId() async {
    final valor = await _client.rpc('my_cliente_id');
    if (valor is int) return valor;
    if (valor is num) return valor.toInt();
    return int.tryParse('$valor');
  }
}
