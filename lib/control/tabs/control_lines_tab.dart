// lib/control/tabs/control_lines_tab.dart
//
// Pestaña de líneas gestionadas por el Control, con detalle de rutas.

import 'package:flutter/material.dart';

import '../../services/transit_service.dart';
import '../widgets/empty_state.dart';

class ControlLinesTab extends StatefulWidget {
  const ControlLinesTab({super.key});

  @override
  State<ControlLinesTab> createState() => _ControlLinesTabState();
}

class _ControlLinesTabState extends State<ControlLinesTab> {
  final TransitService _transit = TransitService();
  late Future<List<Map<String, dynamic>>> _lines = _transit.myManagedLines();

  void _reload() => setState(() {
        _lines = _transit.myManagedLines();
      });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              const Expanded(child: Text('Líneas que gestionas')),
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
            future: _lines,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const LoadingState(label: 'Cargando líneas…');
              }
              if (snap.hasError) {
                return ErrorState(error: snap.error!, onRetry: _reload);
              }
              final list = snap.data ?? [];
              if (list.isEmpty) {
                return const EmptyState(
                  icon: Icons.alt_route,
                  message: 'No gestionas ninguna línea todavía.',
                );
              }
              return ListView.builder(
                itemCount: list.length,
                itemBuilder: (context, i) {
                  final l = list[i];
                  final idLinea = l['id_linea'];
                  final nombre =
                      (l['nombre_linea'] as String?) ?? 'Línea $idLinea';
                  final descripcion = (l['descripcion'] as String?) ?? '';
                  final activo = l['activo'] == true;
                  return ListTile(
                    leading: const Icon(Icons.alt_route),
                    title: Text(nombre),
                    subtitle: Text(descripcion),
                    trailing: Chip(
                      label: Text(activo ? 'Activa' : 'Inactiva'),
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => _LineDetailScreen(
                          lineId: idLinea is int
                              ? idLinea
                              : int.tryParse('$idLinea') ?? 0,
                          lineName: nombre,
                        ),
                      ),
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
}

class _LineDetailScreen extends StatelessWidget {
  final int lineId;
  final String lineName;
  const _LineDetailScreen({required this.lineId, required this.lineName});

  @override
  Widget build(BuildContext context) {
    final transit = TransitService();
    return Scaffold(
      appBar: AppBar(title: Text(lineName)),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: transit.listRoutes(idLinea: lineId),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const LoadingState(label: 'Cargando rutas…');
          }
          if (snap.hasError) {
            return ErrorState(
              error: snap.error!,
              onRetry: () => Navigator.of(context).maybePop(),
            );
          }
          final list = snap.data ?? [];
          if (list.isEmpty) {
            return const EmptyState(
              icon: Icons.route,
              message: 'Esta línea no tiene rutas definidas.',
            );
          }
          return ListView(
            children: [
              for (final r in list)
                ListTile(
                  leading: const Icon(Icons.route),
                  title: Text(
                    (r['nombre_ruta'] as String?) ??
                        'Ruta ${r['id_ruta']}',
                  ),
                  subtitle: Text(
                    (r['descripcion_trazado'] as String?) ?? '',
                  ),
                  trailing: Chip(
                    label: Text(r['activo'] == true ? 'Activa' : 'Inactiva'),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
