import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/auth_service.dart';
import '../control/tarifas_linea/tarifa_distancia_modelo.dart';
import 'catalogo_vehiculo.dart';
import 'dashboard_stats.dart';
import 'editar_chofer_datos.dart';
import 'historial_cambio_rol.dart';
import 'linea_dropdown_item.dart';
import 'parada.dart';
import 'punto_control.dart';
import 'ruta_alterna_store.dart';
import 'ruta_historial.dart';
import 'ruta_preview.dart';
import 'usuarios_por_linea.dart';
import 'usuarios_por_rol.dart';
import 'vehiculo_historial.dart';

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
    final resultados = await Future.wait<dynamic>([
      _client.from('linea').select('id_linea'),
      _client.from('profiles').select('id, role'),
      _client.from('persona').select('id_persona, id_usuario'),
      _client.from('chofer').select('id_chofer, id_persona'),
      _client.from('vehiculo').select('id_vehiculo, id_chofer'),
    ]);

    List<Map<String, dynamic>> filas(dynamic valor) => (valor as List)
        .map((fila) => Map<String, dynamic>.from(fila as Map))
        .toList();

    final lineas = filas(resultados[0]);
    final perfiles = filas(resultados[1]);
    final personas = filas(resultados[2]);
    final choferes = filas(resultados[3]);
    final vehiculos = filas(resultados[4]);

    final porRol = contarUsuariosPorRol(perfiles);
    final totalUsuarios = porRol.values.fold<int>(0, (total, n) => total + n);
    final vehiculosChoferes = contarVehiculosDeChoferes(
      perfiles: perfiles,
      personas: personas,
      choferes: choferes,
      vehiculos: vehiculos,
    );

    return {
      'lineas': lineas.length,
      'clientes': porRol['cliente'] ?? 0,
      'choferes': porRol['chofer'] ?? 0,
      'controles': porRol['control'] ?? 0,
      'admins': porRol['admin'] ?? 0,
      'total_usuarios': totalUsuarios,
      'vehiculos': vehiculosChoferes,
    };
  }

  // ===========================================================================
  // Usuarios y roles
  // ===========================================================================

  /// Busca usuarios por nombre, correo o rol y opcionalmente por rol y línea.
  Future<List<Map<String, dynamic>>> searchUsers({
    String? query,
    AppRole? rol,
    int? idLinea,
  }) async {
    final users = await _auth.listUsers();
    final usuarios = users
        .where(
          (u) => usuarioCoincideConBusqueda(
            fullName: u.fullName,
            email: u.email,
            role: u.role,
            query: query,
          ),
        )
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

    if (usuarios.isEmpty) return <Map<String, dynamic>>[];

    if (!usuariosRequierenLinea(usuarios, rol: rol)) {
      return aplicarFiltrosUsuarios(
        usuarios: usuarios,
        rol: rol,
        idLinea: idLinea,
      );
    }

    List<Map<String, dynamic>> filas(dynamic valor) => (valor as List)
        .map((fila) => Map<String, dynamic>.from(fila as Map))
        .toList();

    Future<List<Map<String, dynamic>>> filasPorIds<T extends Object>(
      String tabla,
      String columna,
      List<T> ids, {
      required String columnas,
    }) async {
      const tamanoLote = 100;
      final lotes = <Future<List<Map<String, dynamic>>>>[];
      for (var inicio = 0; inicio < ids.length; inicio += tamanoLote) {
        final fin = inicio + tamanoLote < ids.length
            ? inicio + tamanoLote
            : ids.length;
        lotes.add(
          _client
              .from(tabla)
              .select(columnas)
              .inFilter(columna, ids.sublist(inicio, fin))
              .then(filas),
        );
      }
      if (lotes.isEmpty) return <Map<String, dynamic>>[];
      final resultados = await Future.wait(lotes);
      return resultados.expand((lote) => lote).toList();
    }

    int? idNumerico(Map<String, dynamic> fila, String clave) {
      final valor = fila[clave];
      if (valor is int) return valor;
      if (valor is num) return valor.toInt();
      if (valor is String) return int.tryParse(valor);
      return null;
    }

    final idsUsuarios = usuarios.map((u) => u['id'] as String).toSet().toList();
    final datosIniciales = await Future.wait<dynamic>([
      filasPorIds(
        'persona',
        'id_usuario',
        idsUsuarios,
        columnas: 'id_persona, id_usuario',
      ),
      _client.from('linea').select('id_linea, nombre_linea'),
    ]);
    final filasPersona = datosIniciales[0] as List<Map<String, dynamic>>;
    final filasLinea = filas(datosIniciales[1]);
    final idsPersona = filasPersona
        .map((p) => idNumerico(p, 'id_persona'))
        .whereType<int>()
        .toSet()
        .toList();

    var filasChofer = <Map<String, dynamic>>[];
    var filasControl = <Map<String, dynamic>>[];
    var filasVehiculo = <Map<String, dynamic>>[];

    if (idsPersona.isNotEmpty) {
      final relaciones = await Future.wait<dynamic>([
        filasPorIds(
          'chofer',
          'id_persona',
          idsPersona,
          columnas: 'id_chofer, id_persona, activo',
        ),
        filasPorIds(
          'control',
          'id_persona',
          idsPersona,
          columnas: 'id_control, id_persona, id_linea, activo',
        ),
      ]);
      filasChofer = relaciones[0] as List<Map<String, dynamic>>;
      filasControl = relaciones[1] as List<Map<String, dynamic>>;

      final idsChofer = filasChofer
          .map((c) => idNumerico(c, 'id_chofer'))
          .whereType<int>()
          .toSet()
          .toList();
      if (idsChofer.isNotEmpty) {
        filasVehiculo = await filasPorIds(
          'vehiculo',
          'id_chofer',
          idsChofer,
          columnas: 'id_vehiculo, id_chofer, id_linea, activo',
        );
      }
    }

    return usuariosFiltradosPorDatosDeLinea(
      usuarios: usuarios,
      personas: filasPersona,
      choferes: filasChofer,
      controles: filasControl,
      vehiculos: filasVehiculo,
      lineas: filasLinea,
      rol: rol,
      idLinea: idLinea,
    );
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

  Future<void> setUserRoleWithLine(
    String userId,
    AppRole newRole,
    int? idLinea,
  ) async {
    await _auth.adminSetRoleWithLine(userId, newRole, idLinea);
  }

  Future<DatosChoferCargados> loadDatosChofer(String userId) async {
    final personas = await _client
        .from('persona')
        .select('id_persona')
        .eq('id_usuario', userId)
        .limit(1);
    if (personas.isEmpty) {
      throw StateError('No se encontró la persona asociada al usuario.');
    }
    final idPersona = (personas.first['id_persona'] as num).toInt();

    final choferes = await _client
        .from('chofer')
        .select('id_chofer, licencia')
        .eq('id_persona', idPersona)
        .limit(1);
    if (choferes.isEmpty) {
      throw StateError('El usuario aún no tiene registro de chofer.');
    }
    final idChofer = (choferes.first['id_chofer'] as num).toInt();

    final vehiculos = await _client
        .from('vehiculo')
        .select(
          'id_vehiculo, placa, id_linea, activo, tipo_vehiculo, '
          'descripcion, asientos_totales, asientos_ocupados, '
          'id_tipo_vehiculo, id_marca_vehiculo, id_modelo_vehiculo',
        )
        .eq('id_chofer', idChofer)
        .order('id_vehiculo');
    final resultados = await Future.wait<dynamic>([
      getLineasParaDropdown(soloActivas: true),
      getCatalogoVehiculos(),
    ]);

    return datosChoferDesdeRespuesta(
      chofer: Map<String, dynamic>.from(choferes.first as Map),
      vehiculos: vehiculos,
      lineas: resultados[0] as List<dynamic>,
      catalogo: resultados[1] as CatalogoVehiculos,
    );
  }

  Future<void> saveDatosChofer(
    String userId,
    DatosChoferFormulario datos,
  ) async {
    await _auth.adminSaveDriverVehicle(
      target: userId,
      license: datos.licencia,
      plate: datos.placa,
      type: datos.tipo,
      description: datos.descripcion,
      seats: datos.asientos,
      lineId: datos.idLinea,
      idTipo: datos.idTipo,
      idMarca: datos.idMarca,
      idModelo: datos.idModelo,
    );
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

  Future<Map<int, bool>> getVisibilidadMapaPorLinea() async {
    final res = await _client
        .from('linea_mapa_visibilidad')
        .select('id_linea, visible_en_cliente');
    return <int, bool>{
      for (final fila in res)
        (fila['id_linea'] as int): fila['visible_en_cliente'] == true,
    };
  }

  Future<void> setVisibilidadMapa(int idLinea, bool visible) async {
    await _client.rpc(
      'set_linea_mapa_visibilidad',
      params: {'p_id_linea': idLinea, 'p_visible': visible},
    );
  }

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
          'fecha_inicio, fecha_fin, cantidad_pasajeros, observacion_tiempo, id_vehiculo, id_chofer, id_control, id_ruta, id_chofer_snapshot, id_control_snapshot, id_vehiculo_snapshot, id_linea_snapshot, placa_snapshot, nombre_chofer_snapshot, nombre_control_snapshot, descripcion_cambio',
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

      final fila = <String, dynamic>{
        ...v,
        'placa': placa,
        'linea_nombre': lineaNombre,
        'transportista': transportista,
      };
      resultado.add({
        'fecha_inicio': v['fecha_inicio'],
        'fecha_fin': v['fecha_fin'],
        'cantidad_pasajeros': v['cantidad_pasajeros'],
        'observacion_tiempo': v['observacion_tiempo'],
        'placa': placaDeHistorial(fila),
        'linea_nombre': lineaDeHistorial(fila),
        'transportista': transportistaDeHistorial(fila),
        'ruta_nombre': rutaNombre,
        'descripcion_cambio': descripcionCambioDeHistorial(fila),
        'id_chofer_snapshot': v['id_chofer_snapshot'],
        'id_control_snapshot': v['id_control_snapshot'],
        'id_vehiculo_snapshot': v['id_vehiculo_snapshot'],
        'id_linea_snapshot': v['id_linea_snapshot'],
        'placa_snapshot': v['placa_snapshot'],
        'nombre_chofer_snapshot': v['nombre_chofer_snapshot'],
        'nombre_control_snapshot': v['nombre_control_snapshot'],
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

    final campos =
        'fecha_inicio, fecha_fin, cantidad_pasajeros, observacion_tiempo, id_vehiculo, id_chofer, id_control, id_ruta, id_chofer_snapshot, id_control_snapshot, id_vehiculo_snapshot, id_linea_snapshot, placa_snapshot, nombre_chofer_snapshot, nombre_control_snapshot, descripcion_cambio';

    final porVehiculo = idsVehiculos.isEmpty
        ? <dynamic>[]
        : await _client
              .from('historial_vehiculo_viaje')
              .select(campos)
              .inFilter('id_vehiculo', idsVehiculos)
              .order('fecha_inicio', ascending: false);
    final porSnapshot = await _client
        .from('historial_vehiculo_viaje')
        .select(campos)
        .eq('id_linea_snapshot', idLinea)
        .order('fecha_inicio', ascending: false);

    final vistos = <String>{};
    final viajes = <Map<String, dynamic>>[];
    for (final fila in <dynamic>[...porVehiculo, ...porSnapshot]) {
      final map = Map<String, dynamic>.from(fila as Map);
      final clave =
          '${map['fecha_inicio']}|${map['id_vehiculo']}|'
          '${map['id_chofer']}|${map['id_vehiculo_snapshot']}';
      if (vistos.add(clave)) viajes.add(map);
    }
    viajes.sort((a, b) {
      final inicioA = a['fecha_inicio']?.toString() ?? '';
      final inicioB = b['fecha_inicio']?.toString() ?? '';
      return inicioB.compareTo(inicioA);
    });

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

      final fila = <String, dynamic>{
        ...v,
        'placa': placa,
        'transportista': transportista,
      };
      resultado.add({
        'fecha_inicio': v['fecha_inicio'],
        'fecha_fin': v['fecha_fin'],
        'cantidad_pasajeros': v['cantidad_pasajeros'],
        'observacion_tiempo': v['observacion_tiempo'],
        'placa': placaDeHistorial(fila),
        'linea_nombre': 'Línea $idLinea',
        'transportista': transportistaDeHistorial(fila),
        'ruta_nombre': rutaNombre,
        'descripcion_cambio': descripcionCambioDeHistorial(fila),
        'id_chofer_snapshot': v['id_chofer_snapshot'],
        'id_control_snapshot': v['id_control_snapshot'],
        'id_vehiculo_snapshot': v['id_vehiculo_snapshot'],
        'id_linea_snapshot': v['id_linea_snapshot'],
        'placa_snapshot': v['placa_snapshot'],
        'nombre_chofer_snapshot': v['nombre_chofer_snapshot'],
        'nombre_control_snapshot': v['nombre_control_snapshot'],
      });
    }

    return resultado;
  }

  Future<List<CambioRolHistorial>> getCambiosRol() async {
    final res = await _client
        .from('historial_cambio_rol')
        .select(
          'id_historial, id_usuario, id_persona, rol_anterior, rol_nuevo, fecha_hora, actor, motivo, detalle',
        )
        .order('fecha_hora', ascending: false);

    final filas = (res as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final ids = <String>{};
    for (final fila in filas) {
      final idUsuario = fila['id_usuario']?.toString();
      final idActor = fila['actor']?.toString();
      if (idUsuario != null && idUsuario.isNotEmpty) ids.add(idUsuario);
      if (idActor != null && idActor.isNotEmpty) ids.add(idActor);
    }

    final nombres = <String, String>{};
    if (ids.isNotEmpty) {
      final perfiles = await _client
          .from('profiles')
          .select('id, full_name')
          .inFilter('id', ids.toList());
      for (final perfil in perfiles as List) {
        final map = Map<String, dynamic>.from(perfil as Map);
        final id = map['id']?.toString();
        if (id != null) {
          nombres[id] = map['full_name']?.toString() ?? '';
        }
      }
    }

    return filas
        .map((fila) => CambioRolHistorial.fromRow(fila, nombres: nombres))
        .toList();
  }

  // ===========================================================================
  // Reportes
  // ===========================================================================

  /// Reporte de choferes activos: cantidad de viajes, multas y línea.
  Future<List<Map<String, dynamic>>> reporteChoferes() async {
    try {
      List<dynamic> choferes = [];
      List<dynamic> viajes = [];
      List<dynamic> multas = [];
      List<dynamic> personas = [];
      List<dynamic> vehiculos = [];
      List<dynamic> lineas = [];

      await Future.wait([
        _client
            .from('chofer')
            .select('id_chofer, licencia, activo, id_persona')
            .eq('activo', true)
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
        _client
            .from('vehiculo')
            .select('id_chofer, id_linea, activo')
            .eq('activo', true)
            .then((r) => vehiculos = r as List)
            .catchError((_) => vehiculos = []),
        _client
            .from('linea')
            .select('id_linea, nombre_linea')
            .then((r) => lineas = r as List)
            .catchError((_) => lineas = []),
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

      final nombresLinea = <int, String>{};
      for (final l in lineas) {
        final id = l['id_linea'] as int?;
        if (id != null) {
          nombresLinea[id] = l['nombre_linea'] as String? ?? '';
        }
      }

      final lineasPorChofer = <int, List<int>>{};
      for (final v in vehiculos) {
        final idChofer = v['id_chofer'] as int?;
        final idLinea = v['id_linea'] as int?;
        if (idChofer == null || idLinea == null) continue;
        lineasPorChofer.putIfAbsent(idChofer, () => []).add(idLinea);
      }

      final resultado = <Map<String, dynamic>>[];
      for (final c in choferes) {
        final idChofer = c['id_chofer'] as int?;
        if (idChofer == null) continue;

        final idPersona = c['id_persona'] as int?;
        final persona = personasMap[idPersona];
        final idsLineas = lineasPorChofer[idChofer] ?? const <int>[];

        resultado.add({
          'id_chofer': idChofer,
          'nombre': persona?['nombre'] ?? 'Sin nombre',
          'ci': persona?['ci'] ?? '',
          'licencia': c['licencia'] ?? '',
          'activo': c['activo'] == true,
          'lineas': _nombresLineas(idsLineas, nombresLinea),
          'ids_lineas': idsLineas,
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

  /// Reporte de control activo: multas emitidas, avisos y línea asignada.
  Future<List<Map<String, dynamic>>> reporteControl() async {
    try {
      List<dynamic> controls = [];
      List<dynamic> multas = [];
      List<dynamic> avisos = [];
      List<dynamic> personas = [];
      List<dynamic> lineas = [];

      await Future.wait([
        _client
            .from('control')
            .select('id_control, activo, id_persona, id_linea')
            .eq('activo', true)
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
        _client
            .from('linea')
            .select('id_linea, nombre_linea')
            .then((r) => lineas = r as List)
            .catchError((_) => lineas = []),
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

      final nombresLinea = <int, String>{};
      for (final l in lineas) {
        final id = l['id_linea'] as int?;
        if (id != null) {
          nombresLinea[id] = l['nombre_linea'] as String? ?? '';
        }
      }

      final resultado = <Map<String, dynamic>>[];
      for (final c in controls) {
        final idControl = c['id_control'] as int?;
        if (idControl == null) continue;

        final idPersona = c['id_persona'] as int?;
        final persona = personasMap[idPersona];
        final idLinea = c['id_linea'] as int?;
        final idsLineas = idLinea == null ? const <int>[] : [idLinea];

        resultado.add({
          'id_control': idControl,
          'nombre': persona?['nombre'] ?? 'Sin nombre',
          'ci': persona?['ci'] ?? '',
          'activo': c['activo'] == true,
          'lineas': _nombresLineas(idsLineas, nombresLinea),
          'ids_lineas': idsLineas,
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

  String _nombresLineas(List<int> ids, Map<int, String> nombres) {
    final nombresLineas = <String>[];
    for (final id in ids) {
      final nombre = nombres[id];
      if (nombre != null && nombre.trim().isNotEmpty) {
        nombresLineas.add(nombre.trim());
      }
    }
    return nombresLineas.join(', ');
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

  /// Distribución de choferes por línea (para gráfico de torta).
  Future<List<Map<String, dynamic>>> lineasConMasChoferes() async {
    final resultados = await Future.wait<dynamic>([
      _client.from('profiles').select('id, role'),
      _client.from('persona').select('id_persona, id_usuario'),
      _client.from('chofer').select('id_chofer, id_persona'),
      _client.from('vehiculo').select('id_chofer, id_linea'),
      _client.from('linea').select('id_linea, nombre_linea'),
    ]);

    List<Map<String, dynamic>> filas(dynamic valor) => (valor as List)
        .map((fila) => Map<String, dynamic>.from(fila as Map))
        .toList();

    return distribucionChoferesPorLinea(
      perfiles: filas(resultados[0]),
      personas: filas(resultados[1]),
      choferes: filas(resultados[2]),
      vehiculos: filas(resultados[3]),
      lineas: filas(resultados[4]),
    );
  }

  /// Lista de líneas para el DropdownButton del dashboard.
  Future<List<Map<String, dynamic>>> getLineasParaDropdown({
    bool soloActivas = false,
  }) async {
    final res = soloActivas
        ? await _client
              .from('linea')
              .select('id_linea, nombre_linea')
              .eq('activo', true)
              .order('nombre_linea')
        : await _client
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
    final rutas =
        filasRuta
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
          'id_aviso, titulo, mensaje, fecha_hora, id_ruta, id_control, id_cliente',
        )
        .order('fecha_hora', ascending: false);

    return (res as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  /// Publica un aviso mediante la RPC `create_aviso`.
  ///
  /// La RPC resuelve el control emisor cuando corresponde y permite avisos
  /// generales del administrador (sin control asociado), evitando el error de
  /// clave foránea que producía insertar `id_control = 0`.
  Future<void> crearAviso({
    required String titulo,
    required String mensaje,
    int? idRuta,
    int? idCliente,
  }) async {
    await _client.rpc(
      'create_aviso',
      params: {
        'p_titulo': titulo.trim(),
        'p_mensaje': mensaje.trim(),
        'p_id_ruta': idRuta,
        'p_id_cliente': idCliente,
      },
    );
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
        .select(
          'id_tarifa, tipo, monto, descripcion, activo, updated_at, '
          'por_distancia, modo_distancia, precio_por_km, precio_ida, '
          'precio_vuelta',
        )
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
    ConfigTarifaDistancia? distancia,
  }) async {
    final updates = <String, dynamic>{
      'monto': monto,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
      if (distancia != null) ...distancia.toRow(),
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
    ConfigTarifaDistancia? distancia,
  }) async {
    await _client.from('tarifa').insert({
      'tipo': tipo.trim(),
      'monto': monto,
      'descripcion': descripcion?.trim(),
      'activo': true,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
      ...?distancia?.toRow(),
    });
  }

  Future<void> eliminarTarifa(int idTarifa) async {
    await _client.from('tarifa').delete().eq('id_tarifa', idTarifa);
  }

  // ===========================================================================
  // Catálogo de vehículos
  // ===========================================================================

  Future<CatalogoVehiculos> getCatalogoVehiculos() async {
    final resultados = await Future.wait<dynamic>([
      _client
          .from('tipo_vehiculo')
          .select('id_tipo_vehiculo, nombre, activo')
          .order('nombre'),
      _client
          .from('marca_vehiculo')
          .select('id_marca_vehiculo, id_tipo_vehiculo, nombre, activo')
          .order('nombre'),
      _client
          .from('modelo_vehiculo')
          .select(
            'id_modelo, id_tipo_vehiculo, id_marca_vehiculo, nombre, activo',
          )
          .order('nombre'),
    ]);

    return catalogoVehiculosDesdeRespuesta(
      tipos: resultados[0] as List<dynamic>,
      marcas: resultados[1] as List<dynamic>,
      modelos: resultados[2] as List<dynamic>,
    );
  }

  Future<void> crearTipoVehiculo(String nombre) async {
    await _client.from('tipo_vehiculo').insert({
      'nombre': nombre.trim(),
      'activo': true,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<void> crearMarcaVehiculo({
    required int idTipo,
    required String nombre,
  }) async {
    await _client.from('marca_vehiculo').insert({
      'id_tipo_vehiculo': idTipo,
      'nombre': nombre.trim(),
      'activo': true,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<void> crearModeloVehiculoCatalogo({
    required int idTipo,
    required int idMarca,
    required String nombre,
  }) async {
    await _client.from('modelo_vehiculo').insert({
      'id_tipo_vehiculo': idTipo,
      'id_marca_vehiculo': idMarca,
      'nombre': nombre.trim(),
      'activo': true,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<List<VehiculoRegistroHistorial>> getHistorialVehiculos() async {
    final resultados = await Future.wait<dynamic>([
      _client.from('profiles').select('id, role'),
      _client.from('persona').select('id_persona, id_usuario, nombre'),
      _client.from('chofer').select('id_chofer, id_persona'),
      _client
          .from('vehiculo')
          .select(
            'id_vehiculo, placa, tipo_vehiculo, created_at, updated_at, '
            'id_chofer, id_tipo_vehiculo, id_marca_vehiculo, id_modelo_vehiculo',
          ),
      _client.from('tipo_vehiculo').select('id_tipo_vehiculo, nombre'),
      _client.from('marca_vehiculo').select('id_marca_vehiculo, nombre'),
      _client.from('modelo_vehiculo').select('id_modelo, nombre'),
    ]);

    List<Map<String, dynamic>> filas(dynamic valor) => (valor as List)
        .map((fila) => Map<String, dynamic>.from(fila as Map))
        .toList();

    final perfiles = filas(resultados[0]);
    final personas = filas(resultados[1]);
    final choferes = filas(resultados[2]);
    final vehiculos = filas(resultados[3]);

    final idsVehiculos = idsVehiculosChoferes(
      perfiles: perfiles,
      personas: personas,
      choferes: choferes,
      vehiculos: vehiculos,
    );

    return vehiculosHistorialDesdeVehiculos(
      idsVehiculos: idsVehiculos,
      vehiculos: vehiculos,
      personas: personas,
      choferes: choferes,
      tipos: filas(resultados[4]),
      marcas: filas(resultados[5]),
      modelos: filas(resultados[6]),
    );
  }

  Future<Set<int>> getIdsVehiculosConViajes() async {
    final res = await _client
        .from('historial_vehiculo_viaje')
        .select('id_vehiculo');

    final ids = <int>{};
    for (final fila in res) {
      final valor = fila['id_vehiculo'];
      if (valor is int) {
        ids.add(valor);
      } else if (valor is num) {
        ids.add(valor.toInt());
      } else if (valor is String) {
        final id = int.tryParse(valor.trim());
        if (id != null) ids.add(id);
      }
    }
    return ids;
  }

  Future<List<ViajeHistorialVehiculo>> getViajesVehiculo(int idVehiculo) async {
    final res = await _client
        .from('historial_vehiculo_viaje')
        .select(
          'fecha_inicio, fecha_fin, observacion_tiempo, cantidad_pasajeros',
        )
        .eq('id_vehiculo', idVehiculo)
        .order('fecha_inicio', ascending: false)
        .limit(50);

    return viajesHistorialDesdeFilas(res);
  }

  // ===========================================================================
  // Modelos de vehículo — compatibilidad con el CRUD simple
  // ===========================================================================

  Future<int> _idTipoVehiculoPorDefecto() async {
    final tipos = await _client
        .from('tipo_vehiculo')
        .select('id_tipo_vehiculo')
        .eq('activo', true)
        .order('nombre')
        .limit(1);
    if (tipos.isEmpty) {
      throw StateError('No hay tipos de vehículo activos en el catálogo.');
    }
    return (tipos.first['id_tipo_vehiculo'] as num).toInt();
  }

  Future<int> _obtenerOCrearMarca({
    required int idTipo,
    required String nombre,
  }) async {
    final texto = nombre.trim();
    final existentes = await _client
        .from('marca_vehiculo')
        .select('id_marca_vehiculo')
        .eq('id_tipo_vehiculo', idTipo)
        .eq('nombre', texto)
        .limit(1);
    if (existentes.isNotEmpty) {
      return (existentes.first['id_marca_vehiculo'] as num).toInt();
    }

    final creada = await _client
        .from('marca_vehiculo')
        .insert({
          'id_tipo_vehiculo': idTipo,
          'nombre': texto,
          'activo': true,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .select('id_marca_vehiculo')
        .single();
    return (creada['id_marca_vehiculo'] as num).toInt();
  }

  Future<List<Map<String, dynamic>>> getModelosVehiculo() async {
    final res = await _client
        .from('modelo_vehiculo')
        .select(
          'id_modelo, nombre, activo, updated_at, '
          'marca_vehiculo!inner(nombre)',
        )
        .order('nombre');

    return (res as List).map((e) {
      final fila = Map<String, dynamic>.from(e as Map);
      final relacion = fila['marca_vehiculo'];
      final nombreMarca = relacion is Map
          ? (relacion['nombre']?.toString().trim() ?? '')
          : '';
      return <String, dynamic>{...fila, 'marca': nombreMarca};
    }).toList();
  }

  Future<void> crearModeloVehiculo({
    required String nombre,
    required String marca,
  }) async {
    final idTipo = await _idTipoVehiculoPorDefecto();
    final idMarca = await _obtenerOCrearMarca(idTipo: idTipo, nombre: marca);
    await crearModeloVehiculoCatalogo(
      idTipo: idTipo,
      idMarca: idMarca,
      nombre: nombre,
    );
  }

  Future<void> actualizarModeloVehiculo({
    required int idModelo,
    required String nombre,
    required String marca,
    required bool activo,
  }) async {
    final idTipo = await _idTipoVehiculoPorDefecto();
    final idMarca = await _obtenerOCrearMarca(idTipo: idTipo, nombre: marca);
    await _client
        .from('modelo_vehiculo')
        .update({
          'id_tipo_vehiculo': idTipo,
          'id_marca_vehiculo': idMarca,
          'nombre': nombre.trim(),
          'activo': activo,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id_modelo', idModelo);
  }

  Future<void> actualizarEstadoModeloVehiculo({
    required int idModelo,
    required bool activo,
  }) async {
    await _client
        .from('modelo_vehiculo')
        .update({
          'activo': activo,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id_modelo', idModelo);
  }

  Future<void> eliminarModeloVehiculo(int idModelo) async {
    await _client.from('modelo_vehiculo').delete().eq('id_modelo', idModelo);
  }
}
