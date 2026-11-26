/// Filtra las filas de los reportes de choferes y control.
///
/// La búsqueda se aplica sobre nombre, carnet, nombres de línea y el monto
/// acumulado de multas. También se puede restringir a una línea específica.
List<Map<String, dynamic>> filtrarReportes(
  List<Map<String, dynamic>> filas, {
  String consulta = '',
  int? idLinea,
}) {
  final termino = consulta.trim().toLowerCase();

  return filas.where((fila) {
    if (idLinea != null) {
      final ids = (fila['ids_lineas'] as List?) ?? const <dynamic>[];
      if (!ids.contains(idLinea)) return false;
    }
    if (termino.isEmpty) return true;

    final nombre = (fila['nombre'] as String? ?? '').toLowerCase();
    final ci = (fila['ci'] as String? ?? '').toLowerCase();
    final lineas = (fila['lineas'] as String? ?? '').toLowerCase();
    final monto = (fila['monto_multas'] as num? ?? 0).toDouble();
    final montoTexto = monto.toStringAsFixed(2);

    return nombre.contains(termino) ||
        ci.contains(termino) ||
        lineas.contains(termino) ||
        montoTexto.contains(termino) ||
        monto.toString().contains(termino);
  }).toList();
}
