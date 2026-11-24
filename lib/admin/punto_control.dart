/// Datos de un punto de control (checkpoint) de una línea.
///
/// Esta clase y sus funciones auxiliares son puras: no dependen de Flutter ni
/// de Supabase, por lo que pueden validarse con pruebas unitarias.
class PuntoControlInput {
  final String nombre;
  final double latitud;
  final double longitud;

  const PuntoControlInput({
    required this.nombre,
    required this.latitud,
    required this.longitud,
  });

  Map<String, dynamic> toRow({required int idLinea, required int orden}) {
    return {
      'id_linea': idLinea,
      'nombre': nombre.trim(),
      'latitud': latitud,
      'longitud': longitud,
      'orden': orden,
    };
  }
}

double? parseCoordenada(String value) {
  return double.tryParse(value.replaceAll(',', '.').trim());
}

bool coordenadaTextoValida(String texto) {
  if (texto.trim().isEmpty) return true;
  final valor = parseCoordenada(texto);
  return valor != null && valor.isFinite;
}

bool esRangoCoordenadas(double? lat, double? lng) {
  if (lat == null || lng == null) return false;
  if (!lat.isFinite || !lng.isFinite) return false;
  if (lat < -90 || lat > 90) return false;
  if (lng < -180 || lng > 180) return false;
  return true;
}

String? validarTextoPuntoControl({
  required String nombre,
  required String latitud,
  required String longitud,
}) {
  if (nombre.trim().isEmpty) {
    return 'El nombre del punto de control es obligatorio';
  }
  final lat = parseCoordenada(latitud);
  final lng = parseCoordenada(longitud);
  if (!esRangoCoordenadas(lat, lng)) {
    return 'Coordenadas inválidas: la latitud debe estar entre -90 y 90, '
        'y la longitud entre -180 y 180.';
  }
  return null;
}

/// Valida la ubicación de la ruta: los dos puntos son obligatorios y deben
/// ser distintos. La ruta es bidireccional, así que esos mismos dos puntos se
/// usan como origen y destino según el sentido del viaje.
String? validarUbicacionRuta({
  required String origen,
  required String destino,
}) {
  final origenLimpio = origen.trim();
  final destinoLimpio = destino.trim();
  if (origenLimpio.isEmpty) {
    return 'El punto de origen es obligatorio';
  }
  if (destinoLimpio.isEmpty) {
    return 'El punto de destino es obligatorio';
  }
  if (origenLimpio.toLowerCase() == destinoLimpio.toLowerCase()) {
    return 'El origen y el destino deben ser puntos distintos';
  }
  return null;
}

/// Indica si una fila de punto de control quedó completamente vacía.
///
/// Los puntos de control son opcionales: una fila vacía se ignora al guardar.
bool puntoControlVacio({
  required String nombre,
  required String latitud,
  required String longitud,
}) {
  return nombre.trim().isEmpty &&
      latitud.trim().isEmpty &&
      longitud.trim().isEmpty;
}

String? validarPuntosControl(List<PuntoControlInput> puntos) {
  // Los puntos de control son opcionales: una línea puede no tener ninguno.
  return null;
}

PuntoControlInput puntoControlFromRow(Map<String, dynamic> row) {
  return PuntoControlInput(
    nombre: (row['nombre'] as String?) ?? '',
    latitud: (row['latitud'] as num).toDouble(),
    longitud: (row['longitud'] as num).toDouble(),
  );
}

List<PuntoControlInput> puntosControlFromRows(List<dynamic> rows) {
  final ordenados =
      rows.map((e) => Map<String, dynamic>.from(e as Map)).toList()
        ..sort((a, b) => (a['orden'] as num).compareTo(b['orden'] as num));
  return ordenados.map(puntoControlFromRow).toList();
}
