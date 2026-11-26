class CambioRolHistorial {
  final int id;
  final String idUsuario;
  final String? idActor;
  final String rolAnterior;
  final String rolNuevo;
  final String detalle;
  final String motivo;
  final DateTime? fecha;
  final String nombreUsuario;
  final String nombreActor;

  const CambioRolHistorial({
    required this.id,
    required this.idUsuario,
    required this.idActor,
    required this.rolAnterior,
    required this.rolNuevo,
    required this.detalle,
    required this.motivo,
    required this.fecha,
    required this.nombreUsuario,
    required this.nombreActor,
  });

  factory CambioRolHistorial.fromRow(
    Map<String, dynamic> row, {
    Map<String, String> nombres = const {},
  }) {
    final idUsuario = _texto(row['id_usuario']);
    final idActor = _textoNull(row['actor']);
    return CambioRolHistorial(
      id: _entero(row['id_historial']),
      idUsuario: idUsuario,
      idActor: idActor.isEmpty ? null : idActor,
      rolAnterior: _texto(row['rol_anterior']),
      rolNuevo: _texto(row['rol_nuevo']),
      detalle: _texto(row['detalle']),
      motivo: _texto(row['motivo']),
      fecha: _fecha(row['fecha_hora']),
      nombreUsuario: nombres[idUsuario] ?? '',
      nombreActor: idActor.isEmpty ? '' : (nombres[idActor] ?? ''),
    );
  }

  String get rolAnteriorEtiqueta => etiquetaRol(rolAnterior);
  String get rolNuevoEtiqueta => etiquetaRol(rolNuevo);

  String get usuarioTexto {
    if (nombreUsuario.isNotEmpty) return nombreUsuario;
    return idUsuario.isEmpty ? 'Usuario desconocido' : 'Usuario $idUsuario';
  }

  String get actorTexto {
    if (nombreActor.isNotEmpty) return nombreActor;
    if (idActor == null) return 'Sistema';
    return 'Usuario $idActor';
  }

  String get fechaTexto {
    if (fecha == null) return 'N/A';
    final f = fecha!.toUtc();
    final dia = f.day.toString().padLeft(2, '0');
    final mes = f.month.toString().padLeft(2, '0');
    return '$dia/$mes/${f.year}';
  }
}

String etiquetaRol(String rol) {
  switch (rol) {
    case 'cliente':
      return 'Cliente';
    case 'chofer':
      return 'Chofer';
    case 'transportista':
      return 'Transportista';
    case 'control':
      return 'Control';
    case 'admin':
      return 'Administrador';
    default:
      return rol.isEmpty ? 'N/A' : rol;
  }
}

String transportistaDeHistorial(Map<String, dynamic> fila) {
  final actual = _texto(fila['transportista']);
  if (actual.isNotEmpty && actual != 'Sin asignar') return actual;

  final snapshot = _texto(fila['nombre_chofer_snapshot']);
  if (snapshot.isNotEmpty) return snapshot;

  final id = fila['id_chofer_snapshot'];
  if (id != null) return 'Chofer #$id';
  return 'Sin asignar';
}

String placaDeHistorial(Map<String, dynamic> fila) {
  final actual = _texto(fila['placa']);
  if (actual.isNotEmpty && actual != 'N/A') return actual;

  final snapshot = _texto(fila['placa_snapshot']);
  if (snapshot.isNotEmpty) return snapshot;
  return 'N/A';
}

String descripcionCambioDeHistorial(Map<String, dynamic> fila) =>
    _texto(fila['descripcion_cambio']);

String lineaDeHistorial(Map<String, dynamic> fila) {
  final actual = _texto(fila['linea_nombre']);
  if (actual.isNotEmpty && actual != 'N/A') return actual;

  final idLinea = fila['id_linea_snapshot'];
  if (idLinea != null) return 'Línea $idLinea';
  return 'N/A';
}

String _texto(dynamic valor) => valor == null ? '' : valor.toString();

String _textoNull(dynamic valor) => valor == null ? '' : valor.toString();

int _entero(dynamic valor) {
  if (valor is int) return valor;
  if (valor is num) return valor.toInt();
  return int.tryParse(_texto(valor)) ?? 0;
}

DateTime? _fecha(dynamic valor) {
  if (valor is DateTime) return valor;
  return DateTime.tryParse(_texto(valor));
}
