class ModeloVehiculo {
  const ModeloVehiculo({
    required this.id,
    required this.nombre,
    required this.marca,
    required this.activo,
  });

  final int id;
  final String nombre;
  final String marca;
  final bool activo;
}

int? _entero(Object? valor) {
  if (valor is int) return valor;
  if (valor is num) return valor.toInt();
  if (valor is String) return int.tryParse(valor.trim());
  return null;
}

ModeloVehiculo modeloVehiculoDesdeFila(Map<String, dynamic> fila) {
  return ModeloVehiculo(
    id: _entero(fila['id_modelo']) ?? 0,
    nombre: (fila['nombre'] as String?)?.trim() ?? '',
    marca: (fila['marca'] as String?)?.trim() ?? '',
    activo: fila['activo'] == true || fila['activo'] == 1,
  );
}

String? validarNombreModelo(String? valor) {
  final texto = valor?.trim() ?? '';
  if (texto.isEmpty) return 'Ingrese el nombre';
  if (texto.length < 2) return 'Mínimo 2 caracteres';
  return null;
}

String? validarMarcaModelo(String? valor) {
  final texto = valor?.trim() ?? '';
  if (texto.isEmpty) return 'Ingrese la marca';
  if (texto.length < 2) return 'Mínimo 2 caracteres';
  return null;
}

String claveModeloVehiculo(String nombre, String marca) =>
    '${nombre.trim().toLowerCase()}|${marca.trim().toLowerCase()}';

String mensajeErrorModeloVehiculo(Object error) {
  final texto = error.toString();
  if (texto.contains('23505') ||
      texto.contains('modelo_vehiculo_nombre_marca_uniq')) {
    return 'Ya existe un modelo con el mismo nombre y marca.';
  }
  return 'Error al guardar el modelo. Intente de nuevo.';
}
