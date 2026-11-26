// lib/control/tabs/control_choferes_tab.dart
//
// Pestaña de choferes registrados con buscador por nombre/CI.

import 'package:flutter/material.dart';

import '../../services/transit_service.dart';
import '../widgets/empty_state.dart';

class ControlChoferesTab extends StatefulWidget {
  const ControlChoferesTab({super.key});

  @override
  State<ControlChoferesTab> createState() => _ControlChoferesTabState();
}

class _ControlChoferesTabState extends State<ControlChoferesTab> {
  final TransitService _transit = TransitService();
  late Future<List<Map<String, dynamic>>> _choferes = _transit.allChoferes();
  String _query = '';

  void _reload() => setState(() {
        _choferes = _transit.allChoferes();
      });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Buscar por nombre o CI…',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              const Expanded(child: Text('Choferes registrados')),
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
            future: _choferes,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const LoadingState(label: 'Cargando choferes…');
              }
              if (snap.hasError) {
                return ErrorState(error: snap.error!, onRetry: _reload);
              }
              final list = snap.data ?? [];
              final filtered = _query.isEmpty
                  ? list
                  : list.where((c) {
                      final p = c['persona'];
                      String nombre = '';
                      String ci = '';
                      if (p is Map) {
                        nombre = (p['nombre'] as String?)?.toLowerCase() ?? '';
                        ci = (p['ci'] as String?)?.toLowerCase() ?? '';
                      }
                      return nombre.contains(_query) || ci.contains(_query);
                    }).toList();
              if (filtered.isEmpty) {
                return const EmptyState(
                  icon: Icons.people_alt_outlined,
                  message: 'No se encontraron choferes.',
                );
              }
              return ListView.builder(
                itemCount: filtered.length,
                itemBuilder: (context, i) {
                  final c = filtered[i];
                  final persona = c['persona'];
                  String nombre = '';
                  String ci = '';
                  String telefono = '';
                  if (persona is Map) {
                    nombre = (persona['nombre'] as String?) ?? '';
                    ci = (persona['ci'] as String?) ?? '';
                    telefono = (persona['telefono'] as String?) ?? '';
                  }
                  final licencia = (c['licencia'] as String?) ?? '—';
                  final activo = c['activo'] == true;
                  return ListTile(
                    leading: const Icon(Icons.badge_outlined),
                    title: Text(nombre.isEmpty
                        ? 'Chofer #${c['id_chofer']}'
                        : nombre),
                    subtitle: Text(
                        'CI: $ci • Lic: $licencia • Tel: $telefono'),
                    trailing: Chip(
                      label: Text(activo ? 'Activo' : 'Inactivo'),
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
