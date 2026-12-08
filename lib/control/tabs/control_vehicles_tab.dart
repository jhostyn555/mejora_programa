// lib/control/tabs/control_vehicles_tab.dart
//
// Pestaña de vehículos activos en lista, con actualización manual y
// pulse a detalle.

import 'package:flutter/material.dart';

import '../services/control_scope_service.dart';
import '../utils/formatters.dart';
import '../widgets/empty_state.dart';
import '../widgets/vehicle_detail_sheet.dart';

class ControlVehiclesTab extends StatefulWidget {
  const ControlVehiclesTab({super.key});

  @override
  State<ControlVehiclesTab> createState() => _ControlVehiclesTabState();
}

class _ControlVehiclesTabState extends State<ControlVehiclesTab> {
  final ControlScopeService _scope = ControlScopeService();
  late Future<List<Map<String, dynamic>>> _vehicles = _scope.activeVehicles();

  void _reload() => setState(() {
        _vehicles = _scope.activeVehicles();
      });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              const Expanded(child: Text('Vehículos activos')),
              IconButton(
                tooltip: 'Actualizar',
                icon: const Icon(Icons.refresh),
                onPressed: _reload,
              ),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _vehicles,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const LoadingState(label: 'Cargando vehículos…');
              }
              if (snap.hasError) {
                return ErrorState(error: snap.error!, onRetry: _reload);
              }
              final list = snap.data ?? [];
              if (list.isEmpty) {
                return const EmptyState(
                  icon: Icons.directions_bus,
                  message: 'No hay vehículos activos ahora mismo.',
                  actionLabel: 'Actualizar',
                );
              }
              return ListView.builder(
                itemCount: list.length,
                itemBuilder: (context, i) {
                  final v = list[i];
                  final placa = (v['placa'] as String?) ?? '—';
                  final chofer =
                      (v['nombre_chofer'] as String?) ?? 'Sin chofer';
                  final linea =
                      (v['nombre_linea'] as String?) ?? 'Sin línea';
                  final lat = _toDouble(v['latitud']);
                  final lng = _toDouble(v['longitud']);
                  return ListTile(
                    leading: const Icon(Icons.directions_bus),
                    title: Text('Placa: $placa'),
                    subtitle: Text('Chofer: $chofer • Línea: $linea'),
                    trailing: lat != null && lng != null
                        ? Chip(
                            label: Text(
                              '${Formatters.coord(lat)}, ${Formatters.coord(lng)}',
                            ),
                          )
                        : null,
                    onTap: () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => VehicleDetailSheet(vehicle: v),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  double? _toDouble(dynamic v) {
    if (v == null) return null;
    if (v is double) return v;
    if (v is int) return v.toDouble();
    return double.tryParse(v.toString());
  }
}
