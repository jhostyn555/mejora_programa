// lib/control/widgets/vehicle_detail_sheet.dart
//
// Bottom sheet con detalles de un vehículo seleccionado en el mapa.

import 'package:flutter/material.dart';
import '../utils/formatters.dart';

/// Hoja inferior que muestra la información de un vehículo.
///
/// Recibe el mapa tal como lo devuelve `TransitService.activeVehicles()`.
class VehicleDetailSheet extends StatelessWidget {
  const VehicleDetailSheet({super.key, required this.vehicle});

  final Map<String, dynamic> vehicle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final placa = (vehicle['placa'] as String?) ?? '—';
    final chofer = (vehicle['nombre_chofer'] as String?) ?? 'Sin chofer';
    final linea = (vehicle['nombre_linea'] as String?) ?? '—';
    final lat = _toDouble(vehicle['latitud']);
    final lng = _toDouble(vehicle['longitud']);
    final idVehiculo = vehicle['id_vehiculo'];
    final idChofer = vehicle['id_chofer'];
    final idLinea = vehicle['id_linea'];

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                const Icon(Icons.directions_bus, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Vehículo $placa',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            _DetailRow(label: 'ID', value: '$idVehiculo'),
            _DetailRow(label: 'Chofer', value: chofer),
            _DetailRow(label: 'ID chofer', value: '$idChofer'),
            _DetailRow(label: 'Línea', value: linea),
            _DetailRow(label: 'ID línea', value: '$idLinea'),
            _DetailRow(label: 'Latitud', value: Formatters.coord(lat)),
            _DetailRow(label: 'Longitud', value: Formatters.coord(lng)),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.close),
                    label: const Text('Cerrar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  double? _toDouble(dynamic v) {
    if (v == null) return null;
    if (v is double) return v;
    if (v is int) return v.toDouble();
    return double.tryParse(v.toString());
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
          ),
          Expanded(child: Text(value, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
