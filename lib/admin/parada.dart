import 'punto_control.dart';

/// Datos de una parada obligatoria de una línea.
///
/// Esta clase y sus funciones auxiliares son puras: no dependen de Flutter ni
/// de Supabase, por lo que pueden validarse con pruebas unitarias.
class ParadaInput {
  final String nombre;
  final double latitud;
  final double longitud;

  const ParadaInput({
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

String? validarTextoParada({
  required String nombre,
  required String latitud,
  required String longitud,
}) {
  if (nombre.trim().isEmpty) {
    return 'El nombre de la parada es obligatorio';
  }
  final lat = parseCoordenada(latitud);
  final lng = parseCoordenada(longitud);
  if (!esRangoCoordenadas(lat, lng)) {
    return 'Coordenadas inválidas: la latitud debe estar entre -90 y 90, '
        'y la longitud entre -180 y 180.';
  }
  return null;
}

/// Las paradas son obligatorias: una línea debe registrar al menos una.
String? validarParadas(List<ParadaInput> paradas) {
  if (paradas.isEmpty) {
    return 'Debe registrar al menos una parada';
  }
  return null;
}

/// Indica si una fila de parada quedó completamente vacía.
bool paradaVacia({
  required String nombre,
  required String latitud,
  required String longitud,
}) {
  return nombre.trim().isEmpty &&
      latitud.trim().isEmpty &&
      longitud.trim().isEmpty;
}

ParadaInput paradaFromRow(Map<String, dynamic> row) {
  return ParadaInput(
    nombre: (row['nombre'] as String?) ?? '',
    latitud: (row['latitud'] as num).toDouble(),
    longitud: (row['longitud'] as num).toDouble(),
  );
}

List<ParadaInput> paradasFromRows(List<dynamic> rows) {
  final ordenados =
      rows.map((e) => Map<String, dynamic>.from(e as Map)).toList()
        ..sort((a, b) => (a['orden'] as num).compareTo(b['orden'] as num));
  return ordenados.map(paradaFromRow).toList();
}
