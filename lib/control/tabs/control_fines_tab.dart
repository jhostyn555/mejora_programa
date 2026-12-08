// lib/control/tabs/control_fines_tab.dart
//
// Pestaña de multas emitidas por el Control, con diálogo para crear nuevas.
//
// Mejoras:
// - Carga los choferes registrados al iniciar la pestaña.
// - El diálogo usa un Dropdown para seleccionar el chofer (evita el error
//   "multa_id_chofer_fkey violation" al escribir un ID que no existe).
// - El monto se calcula automáticamente: 2 Bs por minuto de retraso.
// - El usuario solo ingresa: chofer (selección), minutos y motivo.

import 'package:flutter/material.dart';

import '../../services/transit_service.dart';
import '../services/control_scope_service.dart';
import '../utils/formatters.dart';
import '../widgets/empty_state.dart';

/// Tarifa por minuto de retraso, en Bolivianos.
const double _bsPorMinuto = 2.0;

class ControlFinesTab extends StatefulWidget {
  const ControlFinesTab({super.key});

  @override
  State<ControlFinesTab> createState() => _ControlFinesTabState();
}

class _ControlFinesTabState extends State<ControlFinesTab> {
  final TransitService _transit = TransitService();
  final ControlScopeService _scope = ControlScopeService();
  late Future<List<Map<String, dynamic>>> _fines =
      _transit.finesIssuedByMe();

  // Lista de choferes cargados una sola vez para usar en el dropdown.
  List<Map<String, dynamic>> _choferes = [];
  bool _choferesCargados = false;

  @override
  void initState() {
    super.initState();
    _cargarChoferes();
  }

  Future<void> _cargarChoferes() async {
    try {
      final choferes = await _scope.choferes();
      if (!mounted) return;
      setState(() {
        _choferes = choferes;
        _choferesCargados = true;
      });
    } catch (_) {
      // Silencioso: si falla, el dropdown mostrará mensaje de "sin choferes".
      if (mounted) setState(() => _choferesCargados = true);
    }
  }

  /// Devuelve un texto legible para un chofer: "Nombre (CI) — Licencia".
  String _labelChofer(Map<String, dynamic> c) {
    final persona = c['persona'];
    String nombre = '';
    String ci = '';
    if (persona is Map) {
      nombre = (persona['nombre'] as String?) ?? '';
      ci = (persona['ci'] as String?) ?? '';
    }
    final id = c['id_chofer'];
    final licencia = (c['licencia'] as String?) ?? '—';
    final nombreFinal =
        nombre.isEmpty ? 'Chofer #$id' : nombre;
    return '$nombreFinal${ci.isNotEmpty ? ' • CI: $ci' : ''} • Lic: $licencia';
  }

  void _reload() => setState(() {
        _fines = _transit.finesIssuedByMe();
      });

  Future<void> _createFine() async {
    if (!_choferesCargados) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cargando choferes, espera un momento…')),
      );
      return;
    }
    if (_choferes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No hay choferes registrados para multar.'),
        ),
      );
      return;
    }

    int? selectedChoferId;
    final minutosCtrl = TextEditingController(text: '0');
    final motivoCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: const Text('Nueva multa'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<int>(
                    initialValue: selectedChoferId,
                    decoration: const InputDecoration(
                      labelText: 'Chofer',
                      border: OutlineInputBorder(),
                    ),
                    items: _choferes.map((c) {
                      final id = c['id_chofer'];
                      final idInt =
                          id is int ? id : int.tryParse('$id') ?? -1;
                      return DropdownMenuItem<int>(
                        value: idInt,
                        child: Text(
                          _labelChofer(c),
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
                    onChanged: (v) =>
                        setStateDialog(() => selectedChoferId = v),
                    validator: (v) =>
                        v == null ? 'Selecciona un chofer' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: minutosCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Minutos de retraso',
                      suffixText: 'min',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setStateDialog(() {}),
                    validator: (v) {
                      final n = int.tryParse(v ?? '');
                      if (n == null || n < 0) {
                        return 'Ingresa minutos válidos (≥ 0)';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: motivoCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Motivo',
                      hintText: 'Ej: Retraso en punto de control',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 2,
                    validator: (v) =>
                        (v == null || v.trim().isEmpty)
                            ? 'Describe el motivo'
                            : null,
                  ),
                  const SizedBox(height: 16),
                  // Cálculo automático en tiempo real.
                  Card(
                    color: Theme.of(ctx).colorScheme.primaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          const Icon(Icons.calculate, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Monto a cobrar: '
                              '${Formatters.bs((int.tryParse(minutosCtrl.text) ?? 0) * _bsPorMinuto)}'
                              '\n($_bsPorMinuto Bs × ${int.tryParse(minutosCtrl.text) ?? 0} min)',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.of(ctx).pop(true);
                }
              },
              child: const Text('Crear multa'),
            ),
          ],
        ),
      ),
    );

    if (result != true) return;

    final minutos = int.tryParse(minutosCtrl.text) ?? 0;
    final monto = minutos * _bsPorMinuto;
    final motivoFinal = motivoCtrl.text.trim().isEmpty
        ? 'Retraso de $minutos min'
        : motivoCtrl.text.trim();

    try {
      await _transit.createFine(
        choferId: selectedChoferId!,
        motivo: motivoFinal,
        monto: monto,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Multa registrada: ${Formatters.bs(monto)} por $minutos min',
          ),
        ),
      );
      _reload();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo crear: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              const Expanded(child: Text('Multas que has emitido')),
              FilledButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Nueva'),
                onPressed: _createFine,
              ),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _fines,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const LoadingState(label: 'Cargando multas…');
              }
              if (snap.hasError) {
                return ErrorState(error: snap.error!, onRetry: _reload);
              }
              final list = snap.data ?? [];
              if (list.isEmpty) {
                return const EmptyState(
                  icon: Icons.gavel,
                  message: 'No has emitido multas todavía.',
                );
              }
              return ListView.builder(
                itemCount: list.length,
                itemBuilder: (context, i) {
                  final m = list[i];
                  final motivo = (m['motivo'] as String?) ?? 'Multa';
                  final monto = Formatters.bs(m['monto']);
                  final estado = Formatters.fineStatus(
                    (m['estado'] as String?),
                  );
                  final fecha = Formatters.fmtDate(m['fecha_hora']);
                  final idMulta = m['id_multa'];
                  return ListTile(
                    leading: const Icon(Icons.gavel),
                    title: Text(motivo),
                    subtitle: Text(
                      'Chofer: ${m['id_chofer']} • $monto • $estado • $fecha',
                    ),
                    trailing: PopupMenuButton<String>(
                      tooltip: 'Cambiar estado',
                      onSelected: (v) async {
                        await _transit.setFineStatus(
                          idMulta is int
                              ? idMulta
                              : int.tryParse('$idMulta') ?? 0,
                          v,
                        );
                        _reload();
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'pendiente',
                          child: Text('Marcar pendiente'),
                        ),
                        PopupMenuItem(
                          value: 'pagada',
                          child: Text('Marcar pagada'),
                        ),
                        PopupMenuItem(
                          value: 'anulada',
                          child: Text('Anular'),
                        ),
                      ],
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
