// lib/control/tabs/control_choferes_tab.dart
//
// Pestaña de choferes registrados con buscador por nombre/CI.

import 'package:flutter/material.dart';

import '../services/calificacion_service.dart';
import '../services/control_scope_service.dart';
import '../widgets/empty_state.dart';
import '../widgets/star_rating_widget.dart';

class ControlChoferesTab extends StatefulWidget {
  const ControlChoferesTab({super.key});

  @override
  State<ControlChoferesTab> createState() => _ControlChoferesTabState();
}

class _ControlChoferesTabState extends State<ControlChoferesTab> {
  final ControlScopeService _scope = ControlScopeService();
  final CalificacionService _calificacion = CalificacionService();
  late Future<List<Map<String, dynamic>>> _choferes = _scope.choferes();
  String _query = '';
  // Cache de promedios: id_chofer -> promedio.
  final Map<int, double> _promedios = {};
  bool _promediosCargados = false;

  void _reload() => setState(() {
        _choferes = _scope.choferes();
        _promediosCargados = false;
      });

  /// Carga los promedios de calificaciones para todos los choferes.
  Future<void> _cargarPromedios(List<Map<String, dynamic>> choferes) async {
    if (_promediosCargados) return;
    final ids = choferes
        .map((c) => c['id_chofer'])
        .whereType<int>()
        .toSet()
        .toList();
    final promedios = await _calificacion.promediosChoferes(ids);
    if (!mounted) return;
    setState(() {
      _promedios.addAll(promedios);
      _promediosCargados = true;
    });
  }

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
              // Disparar carga async de promedios (no bloquea el build).
              if (list.isNotEmpty && !_promediosCargados) {
                _cargarPromedios(list);
              }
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
                  final idChofer = c['id_chofer'] is int
                      ? c['id_chofer'] as int
                      : int.tryParse('${c['id_chofer']}') ?? -1;
                  final promedio = _promedios[idChofer] ?? 0.0;
                  return ListTile(
                    leading: const Icon(Icons.badge_outlined),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(nombre.isEmpty
                              ? 'Chofer #${c['id_chofer']}'
                              : nombre),
                        ),
                        if (promedio > 0)
                          StarRatingDisplay(
                            rating: promedio,
                            size: 14,
                          ),
                      ],
                    ),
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
