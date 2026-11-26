import 'package:flutter/material.dart';

import 'cliente_registro_service.dart';
import 'selector_linea.dart';

Future<void> mostrarRegistrarLineaDialog({
  required BuildContext context,
  required ClienteRegistroService service,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _RegistrarLineaDialog(service: service),
  );
}

class _RegistrarLineaDialog extends StatefulWidget {
  const _RegistrarLineaDialog({required this.service});

  final ClienteRegistroService service;

  @override
  State<_RegistrarLineaDialog> createState() => _RegistrarLineaDialogState();
}

class _RegistrarLineaDialogState extends State<_RegistrarLineaDialog> {
  late final ClienteRegistroService _service;
  late Future<List<Map<String, dynamic>>> _lineas;
  Map<String, dynamic>? _seleccionada;
  bool _guardando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = widget.service;
    _lineas = _service.lineasDisponibles();
  }

  void _recargar() => setState(() {
    _seleccionada = null;
    _lineas = _service.lineasDisponibles();
  });

  Future<void> _guardar() async {
    final linea = _seleccionada;
    if (linea == null) {
      setState(() => _error = 'Selecciona la línea que vas a tomar.');
      return;
    }
    final idLinea = linea['id_linea'];
    final id = idLinea is int ? idLinea : int.tryParse('$idLinea');
    if (id == null) {
      setState(() => _error = 'La línea seleccionada no es válida.');
      return;
    }

    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await _service.registrarLinea(id);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Línea registrada correctamente')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'No se pudo registrar la línea: $e');
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Registrar línea'),
      content: SizedBox(
        width: 420,
        height: 380,
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _lineas,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return Column(
                children: [
                  Text('No se pudieron cargar las líneas: ${snap.error}'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _recargar,
                    child: const Text('Reintentar'),
                  ),
                ],
              );
            }
            final lineas = snap.data ?? const <Map<String, dynamic>>[];
            final seleccionada = _seleccionada?['nombre_linea'];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (seleccionada != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Seleccionada: $seleccionada',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                Expanded(
                  child: SelectorLinea(
                    lineas: lineas,
                    seleccionadaId: _idDe(_seleccionada),
                    onSeleccionar: (linea) =>
                        setState(() => _seleccionada = linea),
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.red, fontSize: 12),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: _guardando ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _guardando ? null : _guardar,
          child: _guardando
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Registrar'),
        ),
      ],
    );
  }

  int? _idDe(Map<String, dynamic>? fila) {
    if (fila == null) return null;
    final valor = fila['id_linea'];
    if (valor is int) return valor;
    if (valor is num) return valor.toInt();
    return int.tryParse('$valor');
  }
}
