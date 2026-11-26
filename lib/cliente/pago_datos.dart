enum MetodoPago { qr, tarjeta }

String metodoPagoDb(MetodoPago metodo) => switch (metodo) {
  MetodoPago.qr => 'qr',
  MetodoPago.tarjeta => 'tarjeta',
};

MetodoPago? metodoPagoDesdeDb(String? valor) => switch (valor?.trim()) {
  'qr' => MetodoPago.qr,
  'tarjeta' => MetodoPago.tarjeta,
  _ => null,
};

List<Map<String, dynamic>> filtrarLineasPorNombre(
  Iterable<Map<String, dynamic>> lineas,
  String consulta,
) {
  final texto = consulta.trim().toLowerCase();
  if (texto.isEmpty) return List<Map<String, dynamic>>.unmodifiable(lineas);
  return lineas
      .where(
        (linea) => (linea['nombre_linea'] as String? ?? '').toLowerCase().contains(
          texto,
        ),
      )
      .toList(growable: false);
}

bool esLineaValida(Map<String, dynamic>? linea) {
  if (linea == null) return false;
  final id = linea['id_linea'];
  final idValido = id is int
      ? id > 0
      : id is num
          ? id > 0
          : int.tryParse('$id') != null && int.parse('$id') > 0;
  final nombre = (linea['nombre_linea'] as String?)?.trim() ?? '';
  return idValido && nombre.isNotEmpty;
}
