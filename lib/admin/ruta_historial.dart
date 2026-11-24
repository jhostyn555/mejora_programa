import 'ruta_preview.dart';

enum TipoRutaAdmin { principal, alterna, otra }

extension TipoRutaAdminLabel on TipoRutaAdmin {
  String get etiqueta => switch (this) {
    TipoRutaAdmin.principal => 'principal',
    TipoRutaAdmin.alterna => 'alterna',
    TipoRutaAdmin.otra => 'otra',
  };

  bool get esSecundaria => this != TipoRutaAdmin.principal;
}

class RutaHistorial {
  final int idRuta;
  final int idLinea;
  final String nombreRuta;
  final String? descripcionTrazado;
  final bool activo;
  final TipoRutaAdmin tipo;

  const RutaHistorial({
    required this.idRuta,
    required this.idLinea,
    required this.nombreRuta,
    this.descripcionTrazado,
    this.activo = true,
    required this.tipo,
  });

  factory RutaHistorial.fromRow(
    Map<String, dynamic> row, {
    required String nombreLinea,
  }) {
    final nombreRuta = (row['nombre_ruta'] as String?) ?? '';
    return RutaHistorial(
      idRuta: (row['id_ruta'] as num).toInt(),
      idLinea: (row['id_linea'] as num).toInt(),
      nombreRuta: nombreRuta,
      descripcionTrazado: row['descripcion_trazado'] as String?,
      activo: row['activo'] != false,
      tipo: clasificarRutaAdmin(nombreRuta, nombreLinea),
    );
  }

  bool get esSecundaria => tipo.esSecundaria;
}

class LineaConRutasHistorial {
  final int idLinea;
  final String nombreLinea;
  final List<RutaHistorial> rutas;

  const LineaConRutasHistorial({
    required this.idLinea,
    required this.nombreLinea,
    required this.rutas,
  });

  List<RutaHistorial> get alternas =>
      rutas.where((r) => r.tipo == TipoRutaAdmin.alterna).toList();
}

String nombreRutaPrincipal(String nombreLinea) {
  final nombre = nombreLinea.trim();
  final completo = '$nombre - Ruta ida/vuelta';
  if (completo.length <= maxNombreRutaAlterna) return completo;
  return completo.substring(0, maxNombreRutaAlterna);
}

TipoRutaAdmin clasificarRutaAdmin(String nombreRuta, String nombreLinea) {
  final ruta = nombreRuta.trim();
  final linea = nombreLinea.trim();
  if (ruta == linea) return TipoRutaAdmin.alterna;
  if (ruta == nombreRutaPrincipal(linea)) return TipoRutaAdmin.principal;
  return TipoRutaAdmin.otra;
}

List<LineaConRutasHistorial> agruparLineasConRutasAlternas({
  required List<Map<String, dynamic>> lineas,
  required List<Map<String, dynamic>> rutas,
}) {
  final nombresPorLinea = <int, String>{};
  for (final fila in lineas) {
    final id = (fila['id_linea'] as num?)?.toInt();
    if (id == null) continue;
    nombresPorLinea[id] = (fila['nombre_linea'] as String?)?.trim() ?? '';
  }

  final rutasPorLinea = <int, List<RutaHistorial>>{};
  for (final fila in rutas) {
    final idLinea = (fila['id_linea'] as num?)?.toInt();
    final nombreLinea = nombresPorLinea[idLinea];
    if (idLinea == null || nombreLinea == null) continue;
    rutasPorLinea.putIfAbsent(idLinea, () => []).add(
      RutaHistorial.fromRow(fila, nombreLinea: nombreLinea),
    );
  }

  final resultado = <LineaConRutasHistorial>[];
  for (final entry in rutasPorLinea.entries) {
    final rutasOrdenadas = List<RutaHistorial>.from(entry.value)
      ..sort((a, b) => a.tipo.index.compareTo(b.tipo.index));
    if (!rutasOrdenadas.any((r) => r.tipo == TipoRutaAdmin.alterna)) continue;
    resultado.add(
      LineaConRutasHistorial(
        idLinea: entry.key,
        nombreLinea: nombresPorLinea[entry.key] ?? '',
        rutas: List<RutaHistorial>.unmodifiable(rutasOrdenadas),
      ),
    );
  }
  resultado.sort((a, b) => a.nombreLinea.compareTo(b.nombreLinea));
  return resultado;
}
