// lib/control/tabs/control_avisos_tab.dart
//
// Pestaña de avisos emitidos por el Control y diálogo para crear nuevos.

import 'package:flutter/material.dart';

import '../../services/transit_service.dart';
import '../utils/formatters.dart';
import '../widgets/empty_state.dart';

class ControlAvisosTab extends StatefulWidget {
  const ControlAvisosTab({super.key});

  @override
  State<ControlAvisosTab> createState() => _ControlAvisosTabState();
}

class _ControlAvisosTabState extends State<ControlAvisosTab> {
  final TransitService _transit = TransitService();
  late Future<List<Map<String, dynamic>>> _avisos = _transit.myAvisos();

  void _reload() => setState(() {
        _avisos = _transit.myAvisos();
      });

  Future<void> _createAviso() async {
    final mensajeCtrl = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nuevo aviso'),
        content: TextField(
          controller: mensajeCtrl,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Mensaje del aviso',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Publicar'),
          ),
        ],
      ),
    );
    if (result != true) return;
    if (mensajeCtrl.text.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El mensaje no puede estar vacío')),
      );
      return;
    }
    try {
      // Aviso global (sin ruta ni cliente específico) — broadcast a todos.
      await _transit.createAviso(mensaje: mensajeCtrl.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aviso publicado')),
      );
      _reload();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo publicar: $e')),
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
              const Expanded(child: Text('Avisos que has publicado')),
              FilledButton.icon(
                icon: const Icon(Icons.campaign),
                label: const Text('Nuevo'),
                onPressed: _createAviso,
              ),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _avisos,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const LoadingState(label: 'Cargando avisos…');
              }
              if (snap.hasError) {
                return ErrorState(error: snap.error!, onRetry: _reload);
              }
              final list = snap.data ?? [];
              if (list.isEmpty) {
                return const EmptyState(
                  icon: Icons.campaign_outlined,
                  message: 'No has publicado avisos todavía.',
                );
              }
              return ListView.builder(
                itemCount: list.length,
                itemBuilder: (context, i) {
                  final a = list[i];
                  final mensaje = (a['mensaje'] as String?) ?? '(sin mensaje)';
                  final fecha = Formatters.fmtDate(a['fecha_hora']);
                  final ruta = a['id_ruta'];
                  final cliente = a['id_cliente'];
                  final destino = (ruta != null && cliente != null)
                      ? 'Ruta $ruta • Cliente $cliente'
                      : (ruta != null
                          ? 'Ruta $ruta'
                          : (cliente != null
                              ? 'Cliente $cliente'
                              : 'Aviso general'));
                  return ListTile(
                    leading: const Icon(Icons.campaign),
                    title: Text(mensaje,
                        maxLines: 2, overflow: TextOverflow.ellipsis),
                    subtitle: Text('$destino • $fecha'),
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
