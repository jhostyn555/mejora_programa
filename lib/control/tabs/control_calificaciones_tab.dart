// lib/control/tabs/control_calificaciones_tab.dart
//
// Pestaña de calificaciones de choferes.
// Permite:
//   - Listar choferes con su promedio de estrellas.
//   - Ver calificaciones anteriores emitidas por el control.
//   - Crear nueva calificacion (estrellas + comentario).

import 'package:flutter/material.dart';

import '../services/calificacion_service.dart';
import '../services/control_scope_service.dart';
import '../utils/formatters.dart';
import '../widgets/empty_state.dart';
import '../widgets/star_rating_widget.dart';

class ControlCalificacionesTab extends StatefulWidget {
  const ControlCalificacionesTab({super.key});

  @override
  State<ControlCalificacionesTab> createState() =>
      _ControlCalificacionesTabState();
}

class _ControlCalificacionesTabState extends State<ControlCalificacionesTab> {
  final ControlScopeService _scope = ControlScopeService();
  final CalificacionService _calificacion = CalificacionService();
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _choferes = [];
  Map<int, double> _promedios = {};
  Map<int, int> _totales = {};
  List<Map<String, dynamic>> _mias = [];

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
      final choferes = await _scope.choferes();
      final ids = choferes
          .map((c) => c['id_chofer'])
          .whereType<int>()
          .toList();
      final promedios = await _calificacion.promediosChoferes(ids);
      final totales = <int, int>{};
      for (final id in ids) {
        totales[id] = await _calificacion.totalChofer(id);
      }
      final mias = await _calificacion.misCalificaciones();
      if (!mounted) return;
      setState(() {
        _choferes = choferes;
        _promedios = promedios;
        _totales = totales;
        _mias = mias;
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

  String _nombreChofer(Map<String, dynamic> c) {
    final persona = c['persona'];
    if (persona is Map) {
      final n = persona['nombre'] as String?;
      if (n != null && n.isNotEmpty) return n;
    }
    return 'Chofer #${c['id_chofer']}';
  }

  Future<void> _calificarChofer(Map<String, dynamic> chofer) async {
    int estrellas = 5;
    final comentarioCtrl = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: Text('Calificar a ${_nombreChofer(chofer)}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Selecciona la cantidad de estrellas:',
                style: TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 8),
              Center(
                child: StarRatingInput(
                  initialRating: estrellas,
                  size: 40,
                  onChanged: (v) =>
                      setStateDialog(() => estrellas = v),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: comentarioCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Comentario (opcional)',
                  hintText: 'Describe el incidente o el buen servicio...',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton.icon(
              icon: const Icon(Icons.star),
              label: const Text('Guardar'),
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
        ),
      ),
    );
    if (result != true) return;
    try {
      await _calificacion.crearCalificacion(
        choferId: chofer['id_chofer'] is int
            ? chofer['id_chofer'] as int
            : int.tryParse('${chofer['id_chofer']}') ?? 0,
        estrellas: estrellas,
        comentario: comentarioCtrl.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Calificacion de $estrellas estrellas registrada.'),
        ),
      );
      _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo calificar: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const LoadingState(label: 'Cargando calificaciones...');
    }
    if (_error != null) {
      return ErrorState(error: _error!, onRetry: _load);
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          // Lista de choferes con promedio.
          const _SectionTitle(title: 'Choferes y promedios'),
          const SizedBox(height: 8),
          if (_choferes.isEmpty)
            const EmptyState(
              icon: Icons.people_outline,
              message: 'No hay choferes registrados.',
            )
          else
            ..._choferes.map((c) {
              final id = c['id_chofer'] is int
                  ? c['id_chofer'] as int
                  : int.tryParse('${c['id_chofer']}') ?? -1;
              final promedio = _promedios[id] ?? 0.0;
              final total = _totales[id] ?? 0;
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    child: Text(_nombreChofer(c).substring(0, 1).toUpperCase()),
                  ),
                  title: Text(_nombreChofer(c)),
                  subtitle: total == 0
                      ? const Text('Sin calificaciones')
                      : StarRatingDisplay(rating: promedio),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (total > 0)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Chip(label: Text('$total')),
                        ),
                      FilledButton.tonalIcon(
                        onPressed: () => _calificarChofer(c),
                        icon: const Icon(Icons.star, size: 16),
                        label: const Text('Calificar'),
                      ),
                    ],
                  ),
                ),
              );
            }),
          const SizedBox(height: 24),
          // Calificaciones emitidas por el control.
          const _SectionTitle(title: 'Calificaciones que has emitido'),
          const SizedBox(height: 8),
          if (_mias.isEmpty)
            const EmptyState(
              icon: Icons.star_border,
              message: 'No has emitido calificaciones todavia.',
            )
          else
            ..._mias.map((m) {
              final estrellas = m['estrellas'] is int
                  ? m['estrellas'] as int
                  : int.tryParse('${m['estrellas']}') ?? 0;
              final comentario = (m['comentario'] as String?) ?? '';
              final fecha = Formatters.fmtDate(m['fecha_hora']);
              return Card(
                child: ListTile(
                  leading: StarRatingDisplay(
                    rating: estrellas.toDouble(),
                    size: 20,
                  ),
                  title: Text('Chofer #${m['id_chofer']}'),
                  subtitle: Text(
                    comentario.isEmpty
                        ? 'Sin comentario - $fecha'
                        : '$comentario - $fecha',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(width: 8),
        const Expanded(child: Divider()),
      ],
    );
  }
}
