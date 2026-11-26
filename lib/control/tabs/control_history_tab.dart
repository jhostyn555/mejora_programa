// lib/control/tabs/control_history_tab.dart
//
// Pestaña de historial de viajes de los choferes de las líneas gestionadas.

import 'package:flutter/material.dart';

import '../../services/transit_service.dart';
import '../services/control_map_service.dart';
import '../utils/formatters.dart';
import '../widgets/empty_state.dart';

class ControlHistoryTab extends StatefulWidget {
  const ControlHistoryTab({super.key});

  @override
  State<ControlHistoryTab> createState() => _ControlHistoryTabState();
}

class _ControlHistoryTabState extends State<ControlHistoryTab> {
  final TransitService _transit = TransitService();
  final ControlMapService _mapService = ControlMapService();
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _viajes = [];
  List<Map<String, dynamic>> _choferes = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final lines = await _transit.myManagedLines();
      final allChoferes = <Map<String, dynamic>>[];
      for (final l in lines) {
        final idLinea = l['id_linea'];
        final idLineaStr = idLinea?.toString() ?? '';
        final idLineaInt = idLinea is int
            ? idLinea
            : int.tryParse(idLineaStr);
        if (idLineaInt == null) continue;
        try {
          final chs = await _transit.choferesOfLine(idLineaInt);
          allChoferes.addAll(chs);
        } catch (_) {
          continue;
        }
      }
      // ChoferIds únicos.
      final choferIds = allChoferes
          .map((c) => c['id_chofer'])
          .whereType<int>()
          .toSet()
          .toList();
      final viajes = await _mapService.tripHistoryForChoferes(choferIds);

      if (!mounted) return;
      setState(() {
        _choferes = allChoferes;
        _viajes = viajes;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  String _nombreChofer(int? idChofer) {
    if (idChofer == null) return '—';
    final c = _choferes.firstWhere(
      (x) => x['id_chofer'] == idChofer,
      orElse: () => {},
    );
    final p = c['persona'];
    if (p is Map) {
      final n = p['nombre'] as String?;
      if (n != null && n.isNotEmpty) return n;
    }
    return 'Chofer #$idChofer';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const LoadingState(label: 'Cargando historial de viajes…');
    }
    if (_error != null) {
      return ErrorState(error: _error!, onRetry: _load);
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              const Expanded(child: Text('Historial de viajes')),
              IconButton(
                tooltip: 'Actualizar',
                icon: const Icon(Icons.refresh),
                onPressed: _load,
              ),
            ],
          ),
        ),
        Expanded(
          child: _viajes.isEmpty
              ? const EmptyState(
                  icon: Icons.history,
                  message: 'No hay viajes registrados para tus líneas.',
                )
              : ListView.builder(
                  itemCount: _viajes.length,
                  itemBuilder: (context, i) {
                    final v = _viajes[i];
                    final idChofer = v['id_chofer'] is int
                        ? v['id_chofer'] as int
                        : null;
                    final fechaIni = Formatters.fmtDate(v['fecha_inicio']);
                    final fechaFin = Formatters.fmtDate(v['fecha_fin']);
                    final pasajeros = v['cantidad_pasajeros'] ?? 0;
                    final observacion =
                        (v['observacion_tiempo'] as String?) ?? '';
                    return ListTile(
                      leading: const Icon(Icons.history),
                      title: Text(_nombreChofer(idChofer)),
                      subtitle: Text(
                        'Inicio: $fechaIni\n'
                        'Fin: $fechaFin\n'
                        'Pasajeros: $pasajeros'
                        '${observacion.isNotEmpty ? " • Obs: $observacion" : ""}',
                      ),
                      isThreeLine: true,
                    );
                  },
                ),
        ),
      ],
    );
  }
}
