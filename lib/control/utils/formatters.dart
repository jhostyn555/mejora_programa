// lib/control/utils/formatters.dart
//
// Helpers de formato para fechas, montos en Bolivianos y coordenadas.

/// Utilidades de presentación para la Vista del Control.
class Formatters {
  Formatters._();

  /// Formatea una fecha ISO o similar a "yyyy-MM-dd HH:mm".
  /// Devuelve '' si [v] es null o vacío.
  static String fmtDate(dynamic v) {
    if (v == null) return '';
    final s = v.toString();
    if (s.isEmpty) return '';
    // Acepta "2024-05-12T14:30:00Z", "2024-05-12 14:30:00", etc.
    final tIndex = s.indexOf('T');
    if (tIndex >= 0) {
      final date = s.substring(0, tIndex);
      final timeFull = s.substring(tIndex + 1);
      final time = timeFull.length >= 5 ? timeFull.substring(0, 5) : timeFull;
      return '$date $time';
    }
    if (s.length >= 16) return s.substring(0, 16);
    return s;
  }

  /// Formatea un monto en Bolivianos.
  static String bs(dynamic monto) {
    if (monto == null) return 'Bs. 0.00';
    final d = monto is num
        ? monto.toDouble()
        : double.tryParse(monto.toString()) ?? 0.0;
    return 'Bs. ${d.toStringAsFixed(2)}';
  }

  /// Trunca coordenadas a 4 decimales para presentación compacta.
  static String coord(double? v) {
    if (v == null) return '—';
    return v.toStringAsFixed(4);
  }

  /// Convierte un texto de estado en una etiqueta legible.
  static String fineStatus(String? estado) {
    switch (estado) {
      case 'pendiente':
        return 'Pendiente';
      case 'pagada':
        return 'Pagada';
      case 'anulada':
        return 'Anulada';
      default:
        return estado ?? '—';
    }
  }
}
