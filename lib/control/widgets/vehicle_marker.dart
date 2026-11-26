// lib/control/widgets/vehicle_marker.dart
//
// Marcador personalizado de vehículo para el mapa de Control.

import 'package:flutter/material.dart';

/// Marcador visual de un vehículo activo en el mapa.
///
/// Recibe la placa y opcionalmente si está seleccionado.
/// Muestra un pin con ícono de bus y la placa debajo.
class VehicleMarker extends StatelessWidget {
  const VehicleMarker({
    super.key,
    required this.placa,
    required this.onTap,
    this.selected = false,
    this.online = true,
  });

  final String placa;
  final VoidCallback onTap;
  final bool selected;
  final bool online;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = selected
        ? theme.colorScheme.primary
        : (online ? const Color(0xFF1976D2) : Colors.grey);

    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(6),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 3,
                  offset: Offset(0, 1),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.directions_bus, color: Colors.white, size: 16),
                const SizedBox(width: 4),
                Text(
                  placa,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          // Triángulo tipo pin.
          CustomPaint(
            size: const Size(10, 6),
            painter: _TrianglePainter(color),
          ),
        ],
      ),
    );
  }
}

class _TrianglePainter extends CustomPainter {
  const _TrianglePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _TrianglePainter oldDelegate) =>
      oldDelegate.color != color;
}
