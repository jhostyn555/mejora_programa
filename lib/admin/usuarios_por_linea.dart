import '../auth/auth_service.dart';
import 'cambiar_rol_dialog.dart';

typedef AsignacionesLineaUsuarios = ({
  Map<String, Map<String, dynamic>> porChofer,
  Map<String, Map<String, dynamic>> porControl,
});

int? _enteroDe(Map<String, dynamic> fila, String clave) {
  final valor = fila[clave];
  if (valor is int) return valor;
  if (valor is num) return valor.toInt();
  if (valor is String) return int.tryParse(valor);
  return null;
}

bool _estaActivo(Map<String, dynamic> fila) =>
    fila['activo'] == true || fila['activo'] == 1;

AsignacionesLineaUsuarios asignacionesLineaPorUsuario({
  required List<Map<String, dynamic>> personas,
  required List<Map<String, dynamic>> choferes,
  required List<Map<String, dynamic>> controles,
  required List<Map<String, dynamic>> vehiculos,
  required List<Map<String, dynamic>> lineas,
}) {
  final nombresLineas = <int, String>{};
  for (final linea in lineas) {
    final idLinea = idLineaDeFila(linea);
    if (idLinea != null) {
      nombresLineas[idLinea] = nombreLineaDeFila(linea);
    }
  }

  final usuarioPorPersona = <int, String>{};
  for (final persona in personas) {
    final idPersona = _enteroDe(persona, 'id_persona');
    final idUsuario = persona['id_usuario'] as String?;
    if (idPersona != null && idUsuario != null) {
      usuarioPorPersona[idPersona] = idUsuario;
    }
  }

  final porChofer = <String, Map<String, dynamic>>{};
  final porControl = <String, Map<String, dynamic>>{};
  final prioridadChofer = <String, int>{};
  final prioridadControl = <String, int>{};

  void asignar({
    required Map<String, Map<String, dynamic>> destino,
    required Map<String, int> prioridades,
    required String idUsuario,
    required int? idLinea,
    required int prioridad,
  }) {
    if (idLinea == null) return;
    final anterior = prioridades[idUsuario];
    if (anterior != null && anterior >= prioridad) return;
    destino[idUsuario] = {
      'id_linea': idLinea,
      'nombre_linea': nombresLineas[idLinea] ?? 'Línea $idLinea',
    };
    prioridades[idUsuario] = prioridad;
  }

  for (final control in controles) {
    if (!_estaActivo(control)) continue;
    final idControl = _enteroDe(control, 'id_control') ?? 0;
    final idPersona = _enteroDe(control, 'id_persona');
    if (idPersona == null) continue;
    final idUsuario = usuarioPorPersona[idPersona];
    if (idUsuario == null) continue;
    asignar(
      destino: porControl,
      prioridades: prioridadControl,
      idUsuario: idUsuario,
      idLinea: idLineaDeFila(control),
      prioridad: idControl,
    );
  }

  final usuarioPorChofer = <int, String>{};
  for (final chofer in choferes) {
    final idChofer = _enteroDe(chofer, 'id_chofer');
    final idPersona = _enteroDe(chofer, 'id_persona');
    if (idChofer == null || idPersona == null) continue;
    final idUsuario = usuarioPorPersona[idPersona];
    if (idUsuario != null) {
      usuarioPorChofer[idChofer] = idUsuario;
    }
  }

  for (final vehiculo in vehiculos) {
    if (!_estaActivo(vehiculo)) continue;
    final idVehiculo = _enteroDe(vehiculo, 'id_vehiculo') ?? 0;
    final idChofer = _enteroDe(vehiculo, 'id_chofer');
    if (idChofer == null) continue;
    final idUsuario = usuarioPorChofer[idChofer];
    if (idUsuario == null) continue;
    asignar(
      destino: porChofer,
      prioridades: prioridadChofer,
      idUsuario: idUsuario,
      idLinea: idLineaDeFila(vehiculo),
      prioridad: idVehiculo,
    );
  }

  return (porChofer: porChofer, porControl: porControl);
}

List<Map<String, dynamic>> enriquecerUsuariosConLinea({
  required List<Map<String, dynamic>> usuarios,
  required AsignacionesLineaUsuarios asignaciones,
}) {
  return usuarios.map((usuario) {
    final idUsuario = usuario['id'] as String?;
    final rol = roleFromString(usuario['role'] as String?);
    final fuente = switch (rol) {
      AppRole.chofer => asignaciones.porChofer,
      AppRole.control => asignaciones.porControl,
      _ => null,
    };
    final asignacion = idUsuario == null || fuente == null
        ? null
        : fuente[idUsuario];
    return <String, dynamic>{
      ...usuario,
      'id_linea': asignacion?['id_linea'],
      'nombre_linea': asignacion?['nombre_linea'],
    };
  }).toList();
}

List<Map<String, dynamic>> filtrarUsuariosPorLinea(
  List<Map<String, dynamic>> usuarios,
  int? idLinea,
) {
  if (idLinea == null) return usuarios.toList();
  return usuarios.where((usuario) {
    final rol = roleFromString(usuario['role'] as String?);
    if (!rolRequiereLinea(rol)) return true;
    return idLineaDeFila(usuario) == idLinea;
  }).toList();
}

List<Map<String, dynamic>> filtrarUsuariosPorRol(
  List<Map<String, dynamic>> usuarios,
  AppRole? rol,
) {
  if (rol == null) return usuarios.toList();
  return usuarios
      .where((usuario) => roleFromString(usuario['role'] as String?) == rol)
      .toList();
}

List<Map<String, dynamic>> aplicarFiltrosUsuarios({
  required List<Map<String, dynamic>> usuarios,
  AppRole? rol,
  int? idLinea,
}) {
  final porRol = filtrarUsuariosPorRol(usuarios, rol);
  return filtrarUsuariosPorLinea(porRol, idLinea);
}

bool usuariosRequierenLinea(
  List<Map<String, dynamic>> usuarios, {
  AppRole? rol,
}) {
  final relevantes = rol == null
      ? usuarios
      : usuarios.where(
          (usuario) => roleFromString(usuario['role'] as String?) == rol,
        );
  return relevantes.any(
    (usuario) => rolRequiereLinea(roleFromString(usuario['role'] as String?)),
  );
}

List<Map<String, dynamic>> usuariosFiltradosPorDatosDeLinea({
  required List<Map<String, dynamic>> usuarios,
  required List<Map<String, dynamic>> personas,
  required List<Map<String, dynamic>> choferes,
  required List<Map<String, dynamic>> controles,
  required List<Map<String, dynamic>> vehiculos,
  required List<Map<String, dynamic>> lineas,
  AppRole? rol,
  int? idLinea,
}) {
  final asignaciones = asignacionesLineaPorUsuario(
    personas: personas,
    choferes: choferes,
    controles: controles,
    vehiculos: vehiculos,
    lineas: lineas,
  );
  final enriquecidos = enriquecerUsuariosConLinea(
    usuarios: usuarios,
    asignaciones: asignaciones,
  );
  return aplicarFiltrosUsuarios(
    usuarios: enriquecidos,
    rol: rol,
    idLinea: idLinea,
  );
}

bool usuarioCoincideConBusqueda({
  required String fullName,
  required String email,
  required AppRole role,
  required String? query,
}) {
  final q = (query ?? '').trim().toLowerCase();
  if (q.isEmpty) return true;
  final roles = <String>[
    role.name,
    if (role == AppRole.chofer) 'transportista',
  ];
  return fullName.toLowerCase().contains(q) ||
      email.toLowerCase().contains(q) ||
      roles.any((valor) => valor.toLowerCase().contains(q));
}

String etiquetaLineaDeUsuario(Map<String, dynamic> usuario) {
  final rol = roleFromString(usuario['role'] as String?);
  if (!rolRequiereLinea(rol)) return '';
  if (idLineaDeFila(usuario) == null) return '';
  return '  •  ${nombreLineaDeFila(usuario)}';
}

String descripcionFiltrosUsuarios({
  AppRole? rol,
  int? idLinea,
  Map<int, String> nombresLineas = const {},
}) {
  final nombreLinea = nombresLineas[idLinea] ?? 'Línea $idLinea';
  final partes = <String>[
    if (rol != null) 'Rol: ${roleLabel(rol)}',
    if (idLinea != null)
      rol == AppRole.cliente
          ? 'Línea: $nombreLinea (no aplica a clientes)'
          : 'Línea: $nombreLinea',
  ];
  return partes.isEmpty ? 'Sin filtros activos' : partes.join('  •  ');
}

String mensajeSinUsuarios({required bool hayFiltros}) => hayFiltros
    ? 'No se encontraron usuarios con los filtros seleccionados'
    : 'No se encontraron usuarios';

String subtituloUsuarioConLinea(Map<String, dynamic> usuario) {
  final email = (usuario['email'] as String?) ?? '';
  final rol = roleFromString(usuario['role'] as String?);
  return '$email  •  ${roleLabel(rol)}${etiquetaLineaDeUsuario(usuario)}';
}
