const _roles = <String>['cliente', 'chofer', 'control', 'admin'];

int? _entero(Object? valor) {
  if (valor is int) return valor;
  if (valor is num) return valor.toInt();
  if (valor is String) return int.tryParse(valor.trim());
  return null;
}

String _normalizarRol(Object? valor) {
  final rol = (valor as String?)?.trim().toLowerCase();
  if (rol == 'transportista') return 'chofer';
  return rol ?? '';
}

bool _esChofer(Object? valor) => _normalizarRol(valor) == 'chofer';

Map<String, int> ajustarConteoRoles(
  Map<String, int> conteo, {
  required String rolAnterior,
  required String rolNuevo,
}) {
  final anterior = _normalizarRol(rolAnterior);
  final nuevo = _normalizarRol(rolNuevo);
  final base = <String, int>{for (final rol in _roles) rol: conteo[rol] ?? 0};

  if (anterior == nuevo ||
      !base.containsKey(anterior) ||
      !base.containsKey(nuevo)) {
    return Map<String, int>.unmodifiable(base);
  }

  final ajustado = <String, int>{...base};
  if (ajustado[anterior]! > 0) {
    ajustado[anterior] = ajustado[anterior]! - 1;
  }
  ajustado[nuevo] = ajustado[nuevo]! + 1;
  return Map<String, int>.unmodifiable(ajustado);
}

Set<int> idsVehiculosChoferes({
  required List<Map<String, dynamic>> perfiles,
  required List<Map<String, dynamic>> personas,
  required List<Map<String, dynamic>> choferes,
  required List<Map<String, dynamic>> vehiculos,
}) {
  final usuariosChofer = <String>{};
  for (final perfil in perfiles) {
    if (!_esChofer(perfil['role'])) continue;
    final id = perfil['id']?.toString() ?? perfil['id_usuario']?.toString();
    if (id != null && id.isNotEmpty) usuariosChofer.add(id);
  }

  final usuarioPorPersona = <int, String>{};
  for (final persona in personas) {
    final idPersona = _entero(persona['id_persona']);
    final idUsuario = persona['id_usuario']?.toString();
    if (idPersona != null && idUsuario != null) {
      usuarioPorPersona[idPersona] = idUsuario;
    }
  }

  final usuarioPorChofer = <int, String>{};
  for (final chofer in choferes) {
    final idChofer = _entero(chofer['id_chofer']);
    final idPersona = _entero(chofer['id_persona']);
    if (idChofer == null || idPersona == null) continue;
    final idUsuario = usuarioPorPersona[idPersona];
    if (idUsuario != null) usuarioPorChofer[idChofer] = idUsuario;
  }

  final idsVehiculos = <int>{};
  for (final vehiculo in vehiculos) {
    final idVehiculo = _entero(vehiculo['id_vehiculo']);
    final idChofer = _entero(vehiculo['id_chofer']);
    final idUsuario = idChofer == null ? null : usuarioPorChofer[idChofer];
    if (idVehiculo != null &&
        idUsuario != null &&
        usuariosChofer.contains(idUsuario)) {
      idsVehiculos.add(idVehiculo);
    }
  }
  return Set<int>.unmodifiable(idsVehiculos);
}

int contarVehiculosDeChoferes({
  required List<Map<String, dynamic>> perfiles,
  required List<Map<String, dynamic>> personas,
  required List<Map<String, dynamic>> choferes,
  required List<Map<String, dynamic>> vehiculos,
}) {
  return idsVehiculosChoferes(
    perfiles: perfiles,
    personas: personas,
    choferes: choferes,
    vehiculos: vehiculos,
  ).length;
}

List<Map<String, dynamic>> distribucionChoferesPorLinea({
  required List<Map<String, dynamic>> perfiles,
  required List<Map<String, dynamic>> personas,
  required List<Map<String, dynamic>> choferes,
  required List<Map<String, dynamic>> vehiculos,
  required List<Map<String, dynamic>> lineas,
}) {
  final usuariosChofer = <String>{};
  for (final perfil in perfiles) {
    if (!_esChofer(perfil['role'])) continue;
    final id = perfil['id']?.toString() ?? perfil['id_usuario']?.toString();
    if (id != null && id.isNotEmpty) usuariosChofer.add(id);
  }

  final usuarioPorPersona = <int, String>{};
  for (final persona in personas) {
    final idPersona = _entero(persona['id_persona']);
    final idUsuario = persona['id_usuario']?.toString();
    if (idPersona != null && idUsuario != null) {
      usuarioPorPersona[idPersona] = idUsuario;
    }
  }

  final choferesPorUsuario = <String, List<int>>{};
  for (final chofer in choferes) {
    final idChofer = _entero(chofer['id_chofer']);
    final idPersona = _entero(chofer['id_persona']);
    if (idChofer == null || idPersona == null) continue;
    final idUsuario = usuarioPorPersona[idPersona];
    if (idUsuario != null && usuariosChofer.contains(idUsuario)) {
      choferesPorUsuario.putIfAbsent(idUsuario, () => <int>[]).add(idChofer);
    }
  }

  final vehiculoPorChofer = <int, Map<String, dynamic>>{};
  for (final vehiculo in vehiculos) {
    final idChofer = _entero(vehiculo['id_chofer']);
    if (idChofer == null) continue;
    final vehiculoActual = vehiculoPorChofer[idChofer];
    final idActual = _entero(vehiculoActual?['id_vehiculo']) ?? 0;
    final idNuevo = _entero(vehiculo['id_vehiculo']) ?? 0;
    if (vehiculoActual == null || idNuevo < idActual) {
      vehiculoPorChofer[idChofer] = vehiculo;
    }
  }

  final nombresLinea = <int, String>{};
  for (final linea in lineas) {
    final idLinea = _entero(linea['id_linea']);
    if (idLinea != null) {
      nombresLinea[idLinea] =
          (linea['nombre_linea'] as String?)?.trim().isNotEmpty == true
          ? linea['nombre_linea'] as String
          : 'Línea $idLinea';
    }
  }

  final cantidades = <String, int>{};
  for (final idUsuario in usuariosChofer) {
    Map<String, dynamic>? vehiculo;
    for (final idChofer in choferesPorUsuario[idUsuario] ?? const <int>[]) {
      final candidato = vehiculoPorChofer[idChofer];
      if (candidato == null) continue;
      final idLinea = _entero(candidato['id_linea']);
      if (idLinea != null) {
        vehiculo = candidato;
        break;
      }
      vehiculo ??= candidato;
    }

    final idLinea = vehiculo == null ? null : _entero(vehiculo['id_linea']);
    final nombre = idLinea == null
        ? (vehiculo == null ? 'Sin vehículo' : 'Sin línea')
        : (nombresLinea[idLinea] ?? 'Línea $idLinea');
    cantidades[nombre] = (cantidades[nombre] ?? 0) + 1;
  }

  return cantidades.entries
      .map((e) => {'nombre_linea': e.key, 'cantidad_choferes': e.value})
      .toList();
}
