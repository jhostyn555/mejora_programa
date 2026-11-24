class LineaDropdownItem {
  final int idLinea;
  final String nombreLinea;
  final String? origenNombre;
  final String? destinoNombre;
  final double? latitudOrigen;
  final double? longitudOrigen;
  final double? latitudDestino;
  final double? longitudDestino;

  const LineaDropdownItem({
    required this.idLinea,
    required this.nombreLinea,
    this.origenNombre,
    this.destinoNombre,
    this.latitudOrigen,
    this.longitudOrigen,
    this.latitudDestino,
    this.longitudDestino,
  });

  factory LineaDropdownItem.fromRow(Map<String, dynamic> row) {
    final idLinea = (row['id_linea'] as num).toInt();
    double? valor(Object? value) => (value as num?)?.toDouble();
    return LineaDropdownItem(
      idLinea: idLinea,
      nombreLinea: (row['nombre_linea'] as String?) ?? 'Línea $idLinea',
      origenNombre: row['origen_nombre'] as String?,
      destinoNombre: row['destino_nombre'] as String?,
      latitudOrigen: valor(row['latitud_origen']),
      longitudOrigen: valor(row['longitud_origen']),
      latitudDestino: valor(row['latitud_destino']),
      longitudDestino: valor(row['longitud_destino']),
    );
  }
}
