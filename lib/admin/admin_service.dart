import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/auth_service.dart';
import 'linea_dropdown_item.dart';
import 'parada.dart';
import 'punto_control.dart';
import 'ruta_alterna_store.dart';
import 'ruta_historial.dart';
import 'ruta_preview.dart';

Future<T> ejecutarConReversion<T>({
  required Future<T> Function() ejecutar,
  required List<Future<void> Function()> revertir,
}) async {
  try {
    return await ejecutar();
  } catch (error, stack) {
    for (final restaurar in revertir.reversed) {
      try {
        await restaurar();
      } catch (_) {}
    }
    Error.throwWithStackTrace(error, stack);
  }
}

/// Servicio del panel administrativo adaptado al esquema REAL de Supabase.
///
/// Tablas y RPC usadas:
///  * `public.profiles`        (id, full_name, role, requested_role)
///  * `public.linea`           (id_linea, nombre_linea, descripcion, activo)
///  * `public.linea_punto_control` (puntos de control ordenados por línea)
///  * `public.linea_parada` (paradas intermedias ordenadas por línea)
///  * `public.historial_vehiculo_viaje` (historial de viajes sin columna 'id')
///  * `public.vehiculo`
///  * `public.chofer`
///  * `public.persona`
///  * `public.ruta`
///  * `public.aviso`
///  * `public.tarifa`
///  * `public.multa`
///  * `public.list_users()`    (RPC para listar usuarios no-admin)
///  * `public.admin_set_role()` (RPC para cambiar rol)
///
/// No se crean tablas nuevas desde Dart. Las tablas `tarifa` y `linea_dia_transito`
/// deben crearse ejecutando los archivos .sql en el SQL Editor de Supabase.
class AdminService {
  AdminService._();
  static final AdminService instance = AdminService._();

  SupabaseClient get _client => Supabase.instance.client;
  final AuthService _auth = AuthService();

  // ===========================================================================
  // Dashboard — estadísticas
  // ===========================================================================

  /// Estadísticas para el Dashboard del administrador.
  Future<Map<String, int>> getDashboardStats() async {
    final lineas = await _client.from('linea').select('id_linea');
    final choferes = await _client.from('chofer').select('id_chofer');
    final controls = await _client.from('control').select('id_control');
    final vehiculos = await _client.from('vehiculo').select('id_vehiculo');

    return {
      'lineas': lineas.length,
      'choferes': choferes.length,
      'controles': controls.length,
      'vehiculos': vehiculos.length,
    };
  }

  // ===========================================================================
  // Usuarios y roles
  // ===========================================================================

  /// Busca usuarios por nombre, correo o rol.
  Future<List<Map<String, dynamic>>> searchUsers({String? query}) async {
    final users = await _auth.listUsers();
    final q = (query ?? '').trim().toLowerCase();
    return users
        .where((u) {
          if (q.isEmpty) return true;
          return u.fullName.toLowerCase().contains(q) ||
              u.email.toLowerCase().contains(q) ||
              u.role.name.toLowerCase().contains(q);
        })
        .map(
          (u) => {
            'id': u.id,
            'email': u.email,
            'full_name': u.fullName,
            'role': u.role.name,
            'requested_role': null,
          },
        )
        .toList();
  }

  /// Usuarios con una solicitud de rol pendiente.
  Future<List<Map<String, dynamic>>> pendingRequests() async {
    final profiles = await _auth.pendingRequests();
    return profiles
        .map(
          (p) => {
            'id': p.id,
            'email': '',
            'full_name': p.fullName,
            'role': p.role.name,
            'requested_role': p.requestedRole?.name,
          },
        )
        .toList();
  }

  /// Cambia el rol de un usuario (llama a la RPC `admin_set_role`).
  Future<void> setUserRole(String userId, AppRole newRole) async {
    await _auth.adminSetRole(userId, newRole);
  }

  /// Aprueba o rechaza una solicitud de rol pendiente.
  Future<void> decideRequest(String userId, bool approve) async {
    await _auth.decideRequest(userId, approve: approve);
  }

  // ===========================================================================
  // Líneas — CRUD sobre public.linea
  // ===========================================================================

  static const _columnasLineaBase =
      'id_linea, nombre_linea, descripcion, activo, created_at';
  static const _columnasLineaUbicacion =
      'origen_nombre, destino_nombre, latitud_origen, longitud_origen, '
      'latitud_destino, longitud_destino';

  Future<List<Map<String, dynamic>>> getLineas() async {
    List<dynamic> res;
    try {
      res = await _client
          .from('linea')
          .select('$_columnasLineaBase, $_columnasLineaUbicacion')
          .order('nombre_linea');
    } catch (_) {
      // Si aún no se ejecutó supabase/add_linea_ubicaciones.sql,
      // seguimos funcionando con las columnas base.
      res = await _client
          .from('linea')
          .select(_columnasLineaBase)
          .order('nombre_linea');
    }
    return res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  /// Puntos de control de una línea, ordenados por su posición.
  ///
  /// No se usa un fallback vacío: si falla la consulta, el error se propaga
  /// para que el diálogo de edición no borre los puntos existentes.
  Future<List<PuntoControlInput>> getPuntosControl(int idLinea) async {
    final res = await _client
        .from('linea_punto_control')
        .select('nombre, latitud, longitud, orden')
        .eq('id_linea', idLinea)
        .order('orden');
    return puntosControlFromRows(res);
  }

  /// Puntos de control de todas las líneas agrupados por `id_linea`.
  Future<Map<int, List<PuntoControlInput>>> getPuntosControlPorLinea() async {
    final res = await _client
        .from('linea_punto_control')
        .select('id_linea, nombre, latitud, longitud, orden')
        .order('id_linea')
        .order('orden');
    final agrupados = <int, List<PuntoControlInput>>{};
    for (final fila in res) {
      final row = Map<String, dynamic>.from(fila as Map);
      final idLinea = row['id_linea'] as int;
      agrupados.putIfAbsent(idLinea, () => []).add(puntoControlFromRow(row));
    }
    return agrupados;
  }

  /// Paradas intermedias de una línea, ordenadas por su posición.
  Future<List<ParadaInput>> getParadas(int idLinea) async {
    final res = await _client
        .from('linea_parada')
        .select('nombre, latitud, longitud, orden')
        .eq('id_linea', idLinea)
        .order('orden');
    return paradasFromRows(res);
  }

  /// Paradas intermedias de todas las líneas agrupadas por `id_linea`.
  Future<Map<int, List<ParadaInput>>> getParadasPorLinea() async {
    final res = await _client
        .from('linea_parada')
        .select('id_linea, nombre, latitud, longitud, orden')
        .order('id_linea')
        .order('orden');
    final agrupados = <int, List<ParadaInput>>{};
    for (final fila in res) {
      final row = Map<String, dynamic>.from(fila as Map);
      final idLinea = row['id_linea'] as int;
      agrupados.putIfAbsent(idLinea, () => []).add(paradaFromRow(row));
    }
    return agrupados;
  }

  Future<void> _replaceParadas(int idLinea, List<ParadaInput> paradas) async {
    final error = validarParadas(paradas);
    if (error != null) throw ArgumentError(error);

    await _client.from('linea_parada').delete().eq('id_linea', idLinea);

    final rows = paradas.asMap().entries.map((entry) {
      return entry.value.toRow(idLinea: idLinea, orden: entry.key + 1);
    }).toList();
    await _client.from('linea_parada').insert(rows);
  }

  Future<void> _replacePuntosControl(
    int idLinea,
    List<PuntoControlInput> puntos, {
    bool permitirVacio = false,
  }) async {
    if (!permitirVacio) {
      final error = validarPuntosControl(puntos);
      if (error != null) throw ArgumentError(error);
    }

    await _client.from('linea_punto_control').delete().eq('id_linea', idLinea);

    final rows = puntos.asMap().entries.map((entry) {
      return entry.value.toRow(idLinea: idLinea, orden: entry.key + 1);
    }).toList();
    if (rows.isEmpty) return;
    await _client.from('linea_punto_control').insert(rows);
  }

  Future<int> createLinea({
    required String nombre,
    String? descripcion,
    String? origenNombre,
    String? destinoNombre,
    double? latitudOrigen,
    double? longitudOrigen,
    double? latitudDestino,
    double? longitudDestino,
    List<PuntoControlInput> puntosControl = const [],
    required List<ParadaInput> paradas,
  }) async {
    final data = <String, dynamic>{
      'nombre_linea': nombre.trim(),
      'descripcion': descripcion?.trim(),
      'activo': true,
    };
    if (origenNombre != null && origenNombre.trim().isNotEmpty) {
      data['origen_nombre'] = origenNombre.trim();
    }
    if (destinoNombre != null && destinoNombre.trim().isNotEmpty) {
      data['destino_nombre'] = destinoNombre.trim();
    }
    if (latitudOrigen != null) data['latitud_origen'] = latitudOrigen;
    if (longitudOrigen != null) data['longitud_origen'] = longitudOrigen;
    if (latitudDestino != null) data['latitud_destino'] = latitudDestino;
    if (longitudDestino != null) data['longitud_destino'] = longitudDestino;

    final inserted = await _client
        .from('linea')
        .insert(data)
        .select('id_linea');
    if (inserted.isEmpty) {
      throw StateError(
        'No se pudo obtener el identificador de la línea creada',
      );
    }
    final idLinea =
        Map<String, dynamic>.from(inserted.first as Map)['id_linea'] as int;

    try {
      await _replacePuntosControl(idLinea, puntosControl);
      await _replaceParadas(idLinea, paradas);
    } catch (_) {
      await deleteLinea(idLinea);
      rethrow;
    }
    return idLinea;
  }

  Future<int> createLineaConRuta({
    required String nombre,
    String? descripcion,
    String? origenNombre,
    String? destinoNombre,
    double? latitudOrigen,
    double? longitudOrigen,
    double? latitudDestino,
    double? longitudDestino,
    List<PuntoControlInput> puntosControl = const [],
    required List<ParadaInput> paradas,
    required RutaPreview ruta,
  }) async {
    final errorRuta = validarRutaPreview(
      nombreLinea: nombre,
      origenNombre: origenNombre ?? '',
      destinoNombre: destinoNombre ?? '',
      paradas: paradas,
    );
    if (errorRuta != null) throw ArgumentError(errorRuta);

    final idLinea = await createLinea(
      nombre: nombre,
      descripcion: descripcion,
      origenNombre: origenNombre,
      destinoNombre: destinoNombre,
      latitudOrigen: latitudOrigen,
      longitudOrigen: longitudOrigen,
      latitudDestino: latitudDestino,
      longitudDestino: longitudDestino,
      puntosControl: puntosControl,
      paradas: paradas,
    );

    try {
      final insertedRuta = await _client
          .from('ruta')
          .insert({
            'id_linea': idLinea,
            'nombre_ruta': ruta.nombreRuta,
            'descripcion_trazado': ruta.descripcionTrazado,
            'activo': true,
          })
          .select('id_ruta');
      if (insertedRuta.isEmpty) {
        throw StateError(
          'No se pudo obtener el identificador de la ruta creada',
        );
      }
      final idRuta =
          Map<String, dynamic>.from(insertedRuta.first as Map)['id_ruta']
              as int;
      await _client
          .from('ruta_linea')
          .insert(ruta.toRows(idRuta: idRuta, idLinea: idLinea));
      return idLinea;
    } catch (e, st) {
      try {
        await deleteLinea(idLinea);
      } catch (limpieza) {
        throw StateError(
          'No se pudo revertir la creación de la línea: $limpieza. '
          'Error original: $e',
        );
      }
      Error.throwWithStackTrace(e, st);
    }
  }

  Future<void> updateLinea(
    int id, {
    String? nombre,
    String? descripcion,
    bool? activo,
    String? origenNombre,
    String? destinoNombre,
    double? latitudOrigen,
    double? longitudOrigen,
    double? latitudDestino,
    double? longitudDestino,
    List<PuntoControlInput>? puntosControl,
    List<ParadaInput>? paradas,
  }) async {
    final updates = <String, dynamic>{};
    if (nombre != null) updates['nombre_linea'] = nombre.trim();
    if (descripcion != null) updates['descripcion'] = descripcion.trim();
    if (activo != null) updates['activo'] = activo;
    if (origenNombre != null) updates['origen_nombre'] = origenNombre.trim();
    if (destinoNombre != null) updates['destino_nombre'] = destinoNombre.trim();
    if (latitudOrigen != null) updates['latitud_origen'] = latitudOrigen;
    if (longitudOrigen != null) updates['longitud_origen'] = longitudOrigen;
    if (latitudDestino != null) updates['latitud_destino'] = latitudDestino;
    if (longitudDestino != null) updates['longitud_destino'] = longitudDestino;

    final anteriores = puntosControl == null
        ? null
        : await getPuntosControl(id);
    final paradasAnteriores = paradas == null ? null : await getParadas(id);
    final lineaAnterior = updates.isEmpty
        ? null
        : await _client.from('linea').select().eq('id_linea', id).maybeSingle();
    final restauracionLinea = lineaAnterior == null
        ? <String, dynamic>{}
        : {for (final key in updates.keys) key: lineaAnterior[key]};

    await ejecutarConReversion<void>(
      ejecutar: () async {
        if (updates.isNotEmpty) {
          await _client.from('linea').update(updates).eq('id_linea', id);
        }
        if (puntosControl != null) {
          await _replacePuntosControl(id, puntosControl);
        }
        if (paradas != null) {
          await _replaceParadas(id, paradas);
        }
      },
      revertir: [
        if (restauracionLinea.isNotEmpty)
          () async {
            await _client
                .from('linea')
                .update(restauracionLinea)
                .eq('id_linea', id);
          },
        if (puntosControl != null)
          () async {
            await _replacePuntosControl(
              id,
              anteriores ?? const [],
              permitirVacio: true,
            );
          },
        if (paradas != null)
          () async {
            await _replaceParadas(id, paradasAnteriores!);
          },
      ],
    );
  }

  /// Las rutas se eliminan primero; puntos de control y paradas se eliminan
  /// por ON DELETE CASCADE.
  Future<void> deleteLinea(int id) async {
    await _client.from('ruta').delete().eq('id_linea', id);
    await _client.from('linea').delete().eq('id_linea', id);
  }

  // ===========================================================================
  // Historiales de línea (viajes de vehículos)
  // ===========================================================================

  /// Historial de viajes con nombre del transportista, placa, fechas,
  /// lugar de partida y llegada. Sin filtrar por línea.
  Future<List<Map<String, dynamic>>> getHistoriales() async {
    // Nota: historial_vehiculo_viaje NO tiene columna 'id', usamos los campos que sí existen
    final res = await _client
        .from('historial_vehiculo_viaje')
        .select(
          'fecha_inicio, fecha_fin, cantidad_pasajeros, observacion_tiempo, id_vehiculo, id_chofer, id_ruta',
        )
        .order('fecha_inicio', ascending: false);

    final viajes = (res as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();

    final resultado = <Map<String, dynamic>>[];

    for (final v in viajes) {
      String placa = 'N/A';
      String lineaNombre = 'N/A';
      String transportista = 'Sin asignar';
      String rutaNombre = 'N/A';

      // Intentar obtener vehículo y línea
      if (v['id_vehiculo'] != null) {
        try {
          final vehiculo = await _client
              .from('vehiculo')
              .select('placa, id_linea')
              .eq('id_vehiculo', v['id_vehiculo'])
              .maybeSingle();
          if (vehiculo != null) {
            final vMap = Map<String, dynamic>.from(vehiculo as Map);
            placa = vMap['placa'] ?? 'N/A';

            if (vMap['id_linea'] != null) {
              try {
                final linea = await _client
                    .from('linea')
                    .select('nombre_linea')
                    .eq('id_linea', vMap['id_linea'])
                    .maybeSingle();
                if (linea != null) {
                  lineaNombre = linea['nombre_linea'] ?? 'N/A';
                }
              } catch (_) {}
            }
          }
        } catch (_) {}
      }

      // Intentar obtener chofer y su nombre
      if (v['id_chofer'] != null) {
        try {
          final chofer = await _client
              .from('chofer')
              .select('id_persona')
              .eq('id_chofer', v['id_chofer'])
              .maybeSingle();
          if (chofer != null) {
            final cMap = Map<String, dynamic>.from(chofer as Map);
            if (cMap['id_persona'] != null) {
              try {
                final persona = await _client
                    .from('persona')
                    .select('nombre')
                    .eq('id_persona', cMap['id_persona'])
                    .maybeSingle();
                if (persona != null) {
                  transportista = persona['nombre'] ?? 'Sin asignar';
                }
              } catch (_) {}
            }
          }
        } catch (_) {}
      }

      // Intentar obtener ruta
      if (v['id_ruta'] != null) {
        try {
          final ruta = await _client
              .from('ruta')
              .select('nombre_ruta')
              .eq('id_ruta', v['id_ruta'])
              .maybeSingle();
          if (ruta != null) {
            rutaNombre = ruta['nombre_ruta'] ?? 'N/A';
          }
        } catch (_) {}
      }

      resultado.add({
        'fecha_inicio': v['fecha_inicio'],
        'fecha_fin': v['fecha_fin'],
        'cantidad_pasajeros': v['cantidad_pasajeros'],
        'observacion_tiempo': v['observacion_tiempo'],
        'placa': placa,
        'linea_nombre': lineaNombre,
        'transportista': transportista,
        'ruta_nombre': rutaNombre,
      });
    }

    return resultado;
  }

  /// Historial de viajes filtrado por una línea específica.
  Future<List<Map<String, dynamic>>> getHistorialesPorLinea(int idLinea) async {
    // Obtener vehículos de esa línea
    final vehiculos = await _client
        .from('vehiculo')
        .select('id_vehiculo')
        .eq('id_linea', idLinea);

    final idsVehiculos = vehiculos
        .map((v) => v['id_vehiculo'])
        .whereType<int>()
        .toList();

    if (idsVehiculos.isEmpty) return [];

    final res = await _client
        .from('historial_vehiculo_viaje')
        .select(
          'fecha_inicio, fecha_fin, cantidad_pasajeros, observacion_tiempo, id_vehiculo, id_chofer, id_ruta',
        )
        .inFilter('id_vehiculo', idsVehiculos)
        .order('fecha_inicio', ascending: false);

    final viajes = (res as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();

    final resultado = <Map<String, dynamic>>[];

    for (final v in viajes) {
      String placa = 'N/A';
      String transportista = 'Sin asignar';
      String rutaNombre = 'N/A';

      // Placa del vehículo
      if (v['id_vehiculo'] != null) {
        try {
          final vehiculo = await _client
              .from('vehiculo')
              .select('placa')
              .eq('id_vehiculo', v['id_vehiculo'])
              .maybeSingle();
          if (vehiculo != null) {
            placa = vehiculo['placa'] ?? 'N/A';
          }
        } catch (_) {}
      }

      // Nombre del chofer
      if (v['id_chofer'] != null) {
        try {
          final chofer = await _client
              .from('chofer')
              .select('id_persona')
              .eq('id_chofer', v['id_chofer'])
              .maybeSingle();
          if (chofer != null) {
            final cMap = Map<String, dynamic>.from(chofer as Map);
            if (cMap['id_persona'] != null) {
              try {
                final persona = await _client
                    .from('persona')
                    .select('nombre')
                    .eq('id_persona', cMap['id_persona'])
                    .maybeSingle();
                if (persona != null) {
                  transportista = persona['nombre'] ?? 'Sin asignar';
                }
              } catch (_) {}
            }
          }
        } catch (_) {}
      }

      // Nombre de la ruta
      if (v['id_ruta'] != null) {
        try {
          final ruta = await _client
              .from('ruta')
              .select('nombre_ruta')
              .eq('id_ruta', v['id_ruta'])
              .maybeSingle();
          if (ruta != null) {
            rutaNombre = ruta['nombre_ruta'] ?? 'N/A';
          }
        } catch (_) {}
      }

      resultado.add({
        'fecha_inicio': v['fecha_inicio'],
        'fecha_fin': v['fecha_fin'],
        'cantidad_pasajeros': v['cantidad_pasajeros'],
        'observacion_tiempo': v['observacion_tiempo'],
        'placa': placa,
        'linea_nombre': 'Línea $idLinea',
        'transportista': transportista,
        'ruta_nombre': rutaNombre,
      });
    }

    return resultado;
  }

  // ===========================================================================
  // Reportes
  // ===========================================================================

  /// Reporte de choferes: cantidad de viajes, multas y estado.
  Future<List<Map<String, dynamic>>> reporteChoferes() async {
    try {
      List<dynamic> choferes = [];
      List<dynamic> viajes = [];
      List<dynamic> multas = [];
      List<dynamic> personas = [];

      await Future.wait([
        _client
            .from('chofer')
            .select('id_chofer, licencia, activo, id_persona')
            .order('id_chofer')
            .then((r) => choferes = r as List)
            .catchError((_) => choferes = []),
        _client
            .from('historial_vehiculo_viaje')
            .select('id_chofer')
            .then((r) => viajes = r as List)
            .catchError((_) => viajes = []),
        _client
            .from('multa')
            .select('id_chofer, monto')
            .then((r) => multas = r as List)
            .catchError((_) => multas = []),
        _client
            .from('persona')
            .select('id_persona, nombre, ci')
            .then((r) => personas = r as List)
            .catchError((_) => personas = []),
      ]);

      if (choferes.isEmpty) return [];

      final viajesPorChofer = <int, int>{};
      for (final v in viajes) {
        final id = v['id_chofer'] as int?;
        if (id != null) {
          viajesPorChofer[id] = (viajesPorChofer[id] ?? 0) + 1;
        }
      }

      final totalMultasPorChofer = <int, double>{};
      final multasCountPorChofer = <int, int>{};
      for (final m in multas) {
        final id = m['id_chofer'] as int?;
        if (id != null) {
          multasCountPorChofer[id] = (multasCountPorChofer[id] ?? 0) + 1;
          totalMultasPorChofer[id] =
              (totalMultasPorChofer[id] ?? 0) +
              (m['monto'] as num? ?? 0).toDouble();
        }
      }

      final personasMap = <int, Map<String, dynamic>>{};
      for (final p in personas) {
        final id = p['id_persona'] as int?;
        if (id != null) {
          personasMap[id] = Map<String, dynamic>.from(p as Map);
        }
      }

      final resultado = <Map<String, dynamic>>[];
      for (final c in choferes) {
        final idChofer = c['id_chofer'] as int?;
        if (idChofer == null) continue;

        final idPersona = c['id_persona'] as int?;
        final persona = personasMap[idPersona];

        resultado.add({
          'id_chofer': idChofer,
          'nombre': persona?['nombre'] ?? 'Sin nombre',
          'ci': persona?['ci'] ?? '',
          'licencia': c['licencia'] ?? '',
          'activo': c['activo'] == true,
          'total_viajes': viajesPorChofer[idChofer] ?? 0,
          'total_multas': multasCountPorChofer[idChofer] ?? 0,
          'monto_multas': totalMultasPorChofer[idChofer] ?? 0,
        });
      }

      return resultado;
    } catch (e) {
      return [];
    }
  }

  /// Reporte de control: cantidad de multas emitidas, avisos publicados.
  Future<List<Map<String, dynamic>>> reporteControl() async {
    try {
      List<dynamic> controls = [];
      List<dynamic> multas = [];
      List<dynamic> avisos = [];
      List<dynamic> personas = [];

      await Future.wait([
        _client
            .from('control')
            .select('id_control, activo, id_persona')
            .order('id_control')
            .then((r) => controls = r as List)
            .catchError((_) => controls = []),
        _client
            .from('multa')
            .select('id_control, monto')
            .then((r) => multas = r as List)
            .catchError((_) => multas = []),
        _client
            .from('aviso')
            .select('id_control')
            .then((r) => avisos = r as List)
            .catchError((_) => avisos = []),
        _client
            .from('persona')
            .select('id_persona, nombre, ci')
            .then((r) => personas = r as List)
            .catchError((_) => personas = []),
      ]);

      if (controls.isEmpty) return [];

      final multasPorControl = <int, int>{};
      final totalMontoPorControl = <int, double>{};
      for (final m in multas) {
        final id = m['id_control'] as int?;
        if (id != null) {
          multasPorControl[id] = (multasPorControl[id] ?? 0) + 1;
          totalMontoPorControl[id] =
              (totalMontoPorControl[id] ?? 0) +
              (m['monto'] as num? ?? 0).toDouble();
        }
      }

      final avisosPorControl = <int, int>{};
      for (final a in avisos) {
        final id = a['id_control'] as int?;
        if (id != null) {
          avisosPorControl[id] = (avisosPorControl[id] ?? 0) + 1;
        }
      }

      final personasMap = <int, Map<String, dynamic>>{};
      for (final p in personas) {
        final id = p['id_persona'] as int?;
        if (id != null) {
          personasMap[id] = Map<String, dynamic>.from(p as Map);
        }
      }

      final resultado = <Map<String, dynamic>>[];
      for (final c in controls) {
        final idControl = c['id_control'] as int?;
        if (idControl == null) continue;

        final idPersona = c['id_persona'] as int?;
        final persona = personasMap[idPersona];

        resultado.add({
          'id_control': idControl,
          'nombre': persona?['nombre'] ?? 'Sin nombre',
          'ci': persona?['ci'] ?? '',
          'activo': c['activo'] == true,
          'total_multas': multasPorControl[idControl] ?? 0,
          'monto_multas': totalMontoPorControl[idControl] ?? 0,
          'total_avisos': avisosPorControl[idControl] ?? 0,
        });
      }

      return resultado;
    } catch (e) {
      return [];
    }
  }

  // ===========================================================================
  // Gráficos estadísticos para el Dashboard
  // ===========================================================================

  /// Multas por línea — 5 registros más recientes.
  /// Filtra por línea si se proporciona idLinea.
  Future<List<Map<String, dynamic>>> multasPorLinea({int? idLinea}) async {
    // Obtener multas ordenadas por fecha descendente
    final res = await _client
        .from('multa')
        .select('id_multa, id_chofer, id_control, monto, estado, fecha_hora')
        .order('fecha_hora', ascending: false)
        .limit(20);

    final multas = (res as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();

    final resultado = <Map<String, dynamic>>[];

    for (final m in multas) {
      String nombreLinea = 'N/A';
      String placa = 'N/A';
      String nombreChofer = 'Sin asignar';
      final monto = (m['monto'] as num? ?? 0).toDouble();
      final estado = m['estado'] as String? ?? 'pendiente';
      final fechaHora = m['fecha_hora'] as String?;

      // Si se filtra por línea, verificar que el chofer pertenezca a esa línea
      if (idLinea != null && m['id_chofer'] != null) {
        final vehiculo = await _client
            .from('vehiculo')
            .select('id_linea')
            .eq('id_chofer', m['id_chofer'])
            .maybeSingle();
        if (vehiculo == null || vehiculo['id_linea'] != idLinea) {
          continue; // Saltar esta multa si no pertenece a la línea seleccionada
        }
      }

      // Obtener datos del chofer
      if (m['id_chofer'] != null) {
        try {
          final chofer = await _client
              .from('chofer')
              .select('id_persona')
              .eq('id_chofer', m['id_chofer'])
              .maybeSingle();
          if (chofer != null) {
            final cMap = Map<String, dynamic>.from(chofer as Map);
            if (cMap['id_persona'] != null) {
              try {
                final persona = await _client
                    .from('persona')
                    .select('nombre')
                    .eq('id_persona', cMap['id_persona'])
                    .maybeSingle();
                if (persona != null) {
                  nombreChofer = persona['nombre'] ?? 'Sin asignar';
                }
              } catch (_) {}
            }

            // Obtener vehículo para placa y línea
            try {
              final vehiculo = await _client
                  .from('vehiculo')
                  .select('placa, id_linea')
                  .eq('id_chofer', m['id_chofer'])
                  .maybeSingle();
              if (vehiculo != null) {
                final vMap = Map<String, dynamic>.from(vehiculo as Map);
                placa = vMap['placa'] ?? 'N/A';

                if (vMap['id_linea'] != null) {
                  try {
                    final linea = await _client
                        .from('linea')
                        .select('nombre_linea')
                        .eq('id_linea', vMap['id_linea'])
                        .maybeSingle();
                    if (linea != null) {
                      nombreLinea = linea['nombre_linea'] ?? 'N/A';
                    }
                  } catch (_) {}
                }
              }
            } catch (_) {}
          }
        } catch (_) {}
      }

      resultado.add({
        'id_multa': m['id_multa'],
        'nombre_linea': nombreLinea,
        'placa': placa,
        'nombre_chofer': nombreChofer,
        'fecha_hora': fechaHora,
        'monto': monto,
        'estado': estado,
      });

      if (resultado.length >= 5) break;
    }

    return resultado;
  }

  // ===========================================================================
  // Gráficos estadísticos para el Dashboard
  // ===========================================================================

  /// Líneas con la cantidad de choferes asignados (para gráfico de torta).
  Future<List<Map<String, dynamic>>> lineasConMasChoferes() async {
    final lineas = await _client.from('linea').select('id_linea, nombre_linea');
    final resultado = <Map<String, dynamic>>[];

    for (final l in lineas) {
      final idLinea = l['id_linea'] as int;

      final vehiculos = await _client
          .from('vehiculo')
          .select('id_chofer')
          .eq('id_linea', idLinea)
          .not('id_chofer', 'is', null);

      final choferIds = vehiculos
          .map((v) => v['id_chofer'])
          .whereType<int>()
          .toSet();

      if (choferIds.isNotEmpty) {
        resultado.add({
          'nombre_linea': l['nombre_linea'] as String? ?? 'Línea $idLinea',
          'cantidad_choferes': choferIds.length,
        });
      }
    }

    resultado.sort(
      (a, b) => (b['cantidad_choferes'] as int).compareTo(
        a['cantidad_choferes'] as int,
      ),
    );
    return resultado.take(5).toList();
  }

  /// Lista de líneas para el DropdownButton del dashboard.
  Future<List<Map<String, dynamic>>> getLineasParaDropdown() async {
    final res = await _client
        .from('linea')
        .select('id_linea, nombre_linea')
        .order('nombre_linea');
    return (res as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<List<LineaDropdownItem>> getLineasConUbicacionParaSelector({
    RutaAlternaStore? store,
  }) async {
    final origen = store ?? SupabaseRutaAlternaStore(_client);
    final filas = await origen.fetchLineasConUbicacion();
    return filas.map(LineaDropdownItem.fromRow).toList();
  }

  Future<int> createRutaAlterna({
    required int idLinea,
    required RutaPreview ruta,
    RutaAlternaStore? store,
  }) async {
    if (idLinea <= 0) {
      throw ArgumentError('Debe seleccionar una línea existente');
    }
    final error = validarRutaPreview(
      nombreLinea: ruta.nombreLinea,
      origenNombre: ruta.origenNombre,
      destinoNombre: ruta.destinoNombre,
      paradas: ruta.paradas,
      maxNombreLinea: maxNombreRutaAlterna,
    );
    if (error != null) throw ArgumentError(error);
    if (ruta.nombreRuta != ruta.nombreLinea) {
      throw ArgumentError(
        'El nombre de la ruta alterna debe coincidir con el nombre de la línea',
      );
    }

    final origen = store ?? SupabaseRutaAlternaStore(_client);
    return origen.createRutaConPuntos(
      ruta: {
        'id_linea': idLinea,
        'nombre_ruta': ruta.nombreRuta,
        'descripcion_trazado': ruta.descripcionTrazado,
        'activo': true,
      },
      puntos: ruta.toRows(idLinea: idLinea),
    );
  }

  Future<List<LineaConRutasHistorial>> getLineasConRutasAlternas({
    RutaAlternaStore? store,
  }) async {
    final origen = store ?? SupabaseRutaAlternaStore(_client);
    final lineas = await origen.fetchLineasConUbicacion();
    final rutas = await origen.fetchRutas();
    return agruparLineasConRutasAlternas(lineas: lineas, rutas: rutas);
  }

  Future<List<Map<String, dynamic>>> getPuntosRuta(
    int idRuta, {
    RutaAlternaStore? store,
  }) {
    final origen = store ?? SupabaseRutaAlternaStore(_client);
    return origen.fetchPuntosRuta(idRuta);
  }

  Future<List<RutaHistorial>> getRutasDeLinea({
    required int idLinea,
    RutaAlternaStore? store,
  }) async {
    final origen = store ?? SupabaseRutaAlternaStore(_client);
    final filasLinea = await origen.fetchLineasConUbicacion();
    final filaLinea = filasLinea.firstWhere(
      (l) => (l['id_linea'] as num?)?.toInt() == idLinea,
      orElse: () => throw ArgumentError('No existe la línea $idLinea'),
    );
    final nombreLinea = (filaLinea['nombre_linea'] as String?) ?? '';
    final filasRuta = await origen.fetchRutas();
    final rutas = filasRuta
        .where((r) => (r['id_linea'] as num?)?.toInt() == idLinea)
        .map((r) => RutaHistorial.fromRow(r, nombreLinea: nombreLinea))
        .toList()
      ..sort((a, b) => a.tipo.index.compareTo(b.tipo.index));
    return rutas;
  }

  Future<void> updateRutaConPuntos({
    required int idRuta,
    required RutaHistorial ruta,
    required RutaPreview rutaPreview,
    RutaAlternaStore? store,
  }) async {
    if (idRuta <= 0) {
      throw ArgumentError('Debe seleccionar una ruta existente');
    }
    final error = validarRutaPreview(
      nombreLinea: rutaPreview.nombreLinea,
      origenNombre: rutaPreview.origenNombre,
      destinoNombre: rutaPreview.destinoNombre,
      paradas: rutaPreview.paradas,
      maxNombreLinea: maxNombreRutaAlterna,
    );
    if (error != null) throw ArgumentError(error);

    final nombreRuta = rutaPreview.nombreRuta.trim();
    if (nombreRuta.isEmpty || nombreRuta.length > maxNombreRutaAlterna) {
      throw ArgumentError(
        'El nombre de la ruta no puede superar $maxNombreRutaAlterna caracteres',
      );
    }
    final nombreEsperado = switch (ruta.tipo) {
      TipoRutaAdmin.principal => nombreRutaPrincipal(rutaPreview.nombreLinea),
      TipoRutaAdmin.alterna => rutaPreview.nombreLinea,
      TipoRutaAdmin.otra => nombreRuta,
    };
    if (nombreRuta != nombreEsperado) {
      throw ArgumentError(
        'El nombre de la ruta ${ruta.tipo.etiqueta} debe ser "$nombreEsperado"',
      );
    }

    final origen = store ?? SupabaseRutaAlternaStore(_client);
    await origen.updateRutaConPuntos(
      idRuta: idRuta,
      ruta: {
        'id_linea': ruta.idLinea,
        'nombre_ruta': nombreRuta,
        'descripcion_trazado': rutaPreview.descripcionTrazado,
        'activo': ruta.activo,
      },
      puntos: rutaPreview.toRows(idLinea: ruta.idLinea),
    );
  }

  /// Días más transitados filtrado por una línea específica.
  Future<List<Map<String, dynamic>>> diasMasTransitadosPorLinea(
    int idLinea,
  ) async {
    final hace7Dias = DateTime.now().subtract(const Duration(days: 6));

    final vehiculos = await _client
        .from('vehiculo')
        .select('id_vehiculo')
        .eq('id_linea', idLinea);

    final idsVehiculos = vehiculos
        .map((v) => v['id_vehiculo'])
        .whereType<int>()
        .toList();

    if (idsVehiculos.isEmpty) return [];

    final res = await _client
        .from('historial_vehiculo_viaje')
        .select('fecha_inicio')
        .inFilter('id_vehiculo', idsVehiculos)
        .gte('fecha_inicio', hace7Dias.toUtc().toIso8601String())
        .order('fecha_inicio');

    final conteoPorDia = <String, int>{};
    for (final v in res) {
      final fechaStr = v['fecha_inicio'] as String?;
      if (fechaStr == null) continue;
      try {
        final fecha = DateTime.parse(fechaStr).toLocal();
        final clave =
            '${fecha.year}-${fecha.month.toString().padLeft(2, '0')}-${fecha.day.toString().padLeft(2, '0')}';
        conteoPorDia[clave] = (conteoPorDia[clave] ?? 0) + 1;
      } catch (_) {}
    }

    return conteoPorDia.entries
        .map((e) => {'fecha': e.key, 'viajes': e.value})
        .toList()
      ..sort((a, b) => (a['fecha'] as String).compareTo(b['fecha'] as String));
  }

  /// Días más transitados (todas las líneas).
  Future<List<Map<String, dynamic>>> diasMasTransitados() async {
    final hace7Dias = DateTime.now().subtract(const Duration(days: 6));

    final res = await _client
        .from('historial_vehiculo_viaje')
        .select('fecha_inicio')
        .gte('fecha_inicio', hace7Dias.toUtc().toIso8601String())
        .order('fecha_inicio');

    final conteoPorDia = <String, int>{};
    for (final v in res) {
      final fechaStr = v['fecha_inicio'] as String?;
      if (fechaStr == null) continue;
      try {
        final fecha = DateTime.parse(fechaStr).toLocal();
        final clave =
            '${fecha.year}-${fecha.month.toString().padLeft(2, '0')}-${fecha.day.toString().padLeft(2, '0')}';
        conteoPorDia[clave] = (conteoPorDia[clave] ?? 0) + 1;
      } catch (_) {}
    }

    return conteoPorDia.entries
        .map((e) => {'fecha': e.key, 'viajes': e.value})
        .toList()
      ..sort((a, b) => (a['fecha'] as String).compareTo(b['fecha'] as String));
  }

  /// Registra o actualiza el transito diario de una línea.
  Future<void> registrarTransitoDiario({
    required int idLinea,
    required DateTime fecha,
    required int cantidadViajes,
    required int cantidadClientes,
  }) async {
    final fechaStr =
        '${fecha.year}-${fecha.month.toString().padLeft(2, '0')}-${fecha.day.toString().padLeft(2, '0')}';

    await _client.from('linea_dia_transito').upsert({
      'id_linea': idLinea,
      'fecha': fechaStr,
      'cantidad_viajes': cantidadViajes,
      'cantidad_clientes': cantidadClientes,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'id_linea, fecha');
  }

  // ===========================================================================
  // Avisos
  // ===========================================================================

  Future<List<Map<String, dynamic>>> getAvisos() async {
    final res = await _client
        .from('aviso')
        .select(
          'id_aviso, mensaje, fecha_hora, id_ruta, id_control, id_cliente',
        )
        .order('fecha_hora', ascending: false);

    return (res as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<void> crearAviso({
    required String mensaje,
    required int idControl,
    int? idRuta,
    String? idCliente,
  }) async {
    await _client.from('aviso').insert({
      'mensaje': mensaje.trim(),
      'id_control': idControl,
      'id_ruta': idRuta,
      'id_cliente': idCliente,
      'fecha_hora': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<void> eliminarAviso(int idAviso) async {
    await _client.from('aviso').delete().eq('id_aviso', idAviso);
  }

  // ===========================================================================
  // Tarifas de viaje (alcaldía / administrador)
  // ===========================================================================

  Future<List<Map<String, dynamic>>> getTarifas() async {
    final res = await _client
        .from('tarifa')
        .select('id_tarifa, tipo, monto, descripcion, activo, updated_at')
        .order('tipo');

    return (res as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<void> actualizarTarifa({
    required int idTarifa,
    required double monto,
    String? tipo,
    String? descripcion,
    bool? activo,
  }) async {
    final updates = <String, dynamic>{
      'monto': monto,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    if (tipo != null) updates['tipo'] = tipo.trim();
    if (descripcion != null) updates['descripcion'] = descripcion.trim();
    if (activo != null) updates['activo'] = activo;

    await _client.from('tarifa').update(updates).eq('id_tarifa', idTarifa);
  }

  Future<void> crearTarifa({
    required String tipo,
    required double monto,
    String? descripcion,
  }) async {
    await _client.from('tarifa').insert({
      'tipo': tipo.trim(),
      'monto': monto,
      'descripcion': descripcion?.trim(),
      'activo': true,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<void> eliminarTarifa(int idTarifa) async {
    await _client.from('tarifa').delete().eq('id_tarifa', idTarifa);
  }
}
