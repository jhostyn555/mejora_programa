import 'dart:async';

import 'package:latlong2/latlong.dart' as latlong;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/supabase_config.dart';
import 'live_map_controller.dart';
import 'live_map_state.dart';
import 'rastreo_chofer_service.dart';

int? _entero(Object? valor) {
  if (valor is int) return valor;
  if (valor is num) return valor.toInt();
  return int.tryParse('$valor'.trim());
}

double? _decimal(Object? valor) {
  if (valor is double) return valor;
  if (valor is num) return valor.toDouble();
  return double.tryParse('$valor'.trim());
}

DateTime? _fecha(Object? valor) {
  if (valor is DateTime) return valor.toUtc();
  if (valor is String) return DateTime.tryParse(valor.trim())?.toUtc();
  return null;
}

bool _booleano(Object? valor) {
  if (valor is bool) return valor;
  final texto = '$valor'.trim().toLowerCase();
  return texto == 'true' || texto == '1';
}

bool _coordenadaValida(double latitud, double longitud) {
  return latitud >= -90 && latitud <= 90 && longitud >= -180 && longitud <= 180;
}

VehiculoEnVivo? vehiculoEnVivoDeRow(Map<String, dynamic> fila) {
  final idVehiculo = _entero(fila['id_vehiculo']);
  final idLinea = _entero(fila['id_linea']);
  final latitud = _decimal(fila['latitud']);
  final longitud = _decimal(fila['longitud']);
  final actualizadoEn = _fecha(fila['updated_at']);
  if (idVehiculo == null ||
      idLinea == null ||
      latitud == null ||
      longitud == null ||
      actualizadoEn == null) {
    return null;
  }
  if (!_coordenadaValida(latitud, longitud)) return null;
  return VehiculoEnVivo(
    idVehiculo: idVehiculo,
    idLinea: idLinea,
    posicion: latlong.LatLng(latitud, longitud),
    actualizadoEn: actualizadoEn,
    activo: _booleano(fila['activo']),
    ubicacionActiva: _booleano(fila['ubicacion_activa']),
  );
}

PuntoControlEnVivo? puntoControlEnVivoDeRow(Map<String, dynamic> fila) {
  final idPuntoControl = _entero(fila['id_punto_control']);
  final latitud = _decimal(fila['latitud']);
  final longitud = _decimal(fila['longitud']);
  if (idPuntoControl == null || latitud == null || longitud == null) {
    return null;
  }
  if (!_coordenadaValida(latitud, longitud)) return null;
  final nombre = '${fila['nombre']}'.trim();
  if (nombre.isEmpty) return null;
  return PuntoControlEnVivo(
    idPuntoControl: idPuntoControl,
    nombre: nombre,
    posicion: latlong.LatLng(latitud, longitud),
  );
}

RutaGtfsLinea? rutaGtfsLineaDeRow(Map<String, dynamic> fila) {
  final codigoRuta = '${fila['codigo_ruta']}'.trim();
  final idLinea = _entero(fila['id_linea']);
  if (codigoRuta.isEmpty || idLinea == null) return null;
  return RutaGtfsLinea(codigoRuta: codigoRuta, idLinea: idLinea);
}

class SupabaseLiveMapSource implements FuenteMapaEnVivo {
  SupabaseLiveMapSource({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  void _requireConfig() {
    if (!isSupabaseInitialized) {
      if (supabaseInitWarning != null) {
        throw StateError(supabaseInitWarning!);
      }
      if (!isSupabaseConfigured) {
        throw StateError(supabaseMissingConfigMessage);
      }
      throw StateError('Supabase no fue inicializado.');
    }
  }

  @override
  Stream<bool> watchVisibilidad(int idLinea) {
    return _watchValor<bool>(
      tabla: 'linea_mapa_visibilidad',
      canal: 'mapa_visibilidad_$idLinea',
      idLinea: idLinea,
      convertir: (fila) => _booleano(fila['visible_en_cliente']),
      valorPorDefecto: false,
    );
  }

  @override
  Stream<List<VehiculoEnVivo>> watchVehiculos(int idLinea) {
    return _watchLista<VehiculoEnVivo>(
      tabla: 'vehiculo_live',
      canal: 'mapa_vehiculos_$idLinea',
      idLinea: idLinea,
      convertir: vehiculoEnVivoDeRow,
    );
  }

  @override
  Stream<List<PuntoControlEnVivo>> watchPuntosControl(int idLinea) {
    return _watchLista<PuntoControlEnVivo>(
      tabla: 'linea_punto_control',
      canal: 'mapa_puntos_$idLinea',
      idLinea: idLinea,
      convertir: puntoControlEnVivoDeRow,
    );
  }

  Stream<T> _watchValor<T>({
    required String tabla,
    required String canal,
    required int idLinea,
    required T Function(Map<String, dynamic>) convertir,
    required T valorPorDefecto,
  }) {
    return _crearStream<T>(
      tabla: tabla,
      canal: canal,
      idLinea: idLinea,
      publicar: (controller, filas) {
        if (filas.isEmpty) {
          controller.add(valorPorDefecto);
          return;
        }
        controller.add(convertir(filas.first));
      },
    );
  }

  Stream<List<T>> _watchLista<T>({
    required String tabla,
    required String canal,
    required int idLinea,
    required T? Function(Map<String, dynamic>) convertir,
  }) {
    return _crearStream<List<T>>(
      tabla: tabla,
      canal: canal,
      idLinea: idLinea,
      publicar: (controller, filas) {
        final valores = <T>[];
        for (final fila in filas) {
          final convertido = convertir(fila);
          if (convertido != null) valores.add(convertido);
        }
        controller.add(List<T>.unmodifiable(valores));
      },
    );
  }

  Stream<T> _crearStream<T>({
    required String tabla,
    required String canal,
    required int idLinea,
    required void Function(StreamController<T>, List<Map<String, dynamic>>)
    publicar,
  }) {
    _requireConfig();
    final controller = StreamController<T>.broadcast();

    Future<void> refrescar() async {
      try {
        final filas = await _client
            .from(tabla)
            .select()
            .eq('id_linea', idLinea);
        if (controller.isClosed) return;
        publicar(
          controller,
          filas.map(Map<String, dynamic>.from).toList(growable: false),
        );
      } catch (e) {
        if (!controller.isClosed) controller.addError(e);
      }
    }

    refrescar();

    final suscripcion = _client
        .channel(canal)
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: tabla,
          callback: (_) => refrescar(),
        )
        .subscribe();

    controller.onCancel = () async {
      await _client.removeChannel(suscripcion);
    };

    return controller.stream;
  }

  Future<List<RutaGtfsLinea>> listarMapeosRutas() async {
    _requireConfig();
    final filas = await _client.from('ruta_gtfs_linea').select();
    final rutas = <RutaGtfsLinea>[];
    for (final fila in filas) {
      final ruta = rutaGtfsLineaDeRow(Map<String, dynamic>.from(fila));
      if (ruta != null) rutas.add(ruta);
    }
    return List<RutaGtfsLinea>.unmodifiable(rutas);
  }
}

class AccionesMapaEnVivo implements AccionesUbicacionChofer {
  AccionesMapaEnVivo({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  void _requireConfig() {
    if (!isSupabaseInitialized) {
      if (supabaseInitWarning != null) throw StateError(supabaseInitWarning!);
      if (!isSupabaseConfigured) throw StateError(supabaseMissingConfigMessage);
      throw StateError('Supabase no fue inicializado.');
    }
  }

  Future<void> establecerVisibilidad(int idLinea, bool visible) async {
    _requireConfig();
    await _client.rpc(
      'set_linea_mapa_visibilidad',
      params: {'p_id_linea': idLinea, 'p_visible': visible},
    );
  }

  @override
  Future<void> actualizarUbicacion(double latitud, double longitud) async {
    _requireConfig();
    await _client.rpc(
      'upsert_vehicle_location',
      params: {'new_lat': latitud, 'new_lng': longitud},
    );
  }

  @override
  Future<void> detenerTracking() async {
    _requireConfig();
    await _client.rpc('stop_vehicle_tracking');
  }
}
