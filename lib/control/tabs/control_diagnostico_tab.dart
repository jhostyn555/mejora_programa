// lib/control/tabs/control_diagnostico_tab.dart
//
// Pestaña de diagnostico: verifica la conexion con Supabase y muestra
// que tablas y RPCs estan accesibles. Util para confirmar que el panel
// de Control y el panel de Admin estan conectados a la misma base.

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../widgets/empty_state.dart';

class ControlDiagnosticoTab extends StatefulWidget {
  const ControlDiagnosticoTab({super.key});

  @override
  State<ControlDiagnosticoTab> createState() => _ControlDiagnosticoTabState();
}

class _ControlDiagnosticoTabState extends State<ControlDiagnosticoTab> {
  bool _loading = true;
  final List<_DiagResult> _results = [];

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    setState(() {
      _loading = true;
      _results.clear();
    });
    final client = Supabase.instance.client;

    final checks = <_TableCheck>[
      _TableCheck('linea', () => client.from('linea').select().limit(1)),
      _TableCheck('ruta', () => client.from('ruta').select().limit(1)),
      _TableCheck('ruta_linea', () => client.from('ruta_linea').select().limit(1)),
      _TableCheck('linea_parada', () => client.from('linea_parada').select().limit(1)),
      _TableCheck('linea_punto_control', () => client.from('linea_punto_control').select().limit(1)),
      _TableCheck('vehiculo', () => client.from('vehiculo').select().limit(1)),
      _TableCheck('chofer', () => client.from('chofer').select().limit(1)),
      _TableCheck('control', () => client.from('control').select().limit(1)),
      _TableCheck('multa', () => client.from('multa').select().limit(1)),
      _TableCheck('aviso', () => client.from('aviso').select().limit(1)),
      _TableCheck('historial_vehiculo_viaje', () => client.from('historial_vehiculo_viaje').select().limit(1)),
      _TableCheck('tarifa', () => client.from('tarifa').select().limit(1)),
      _TableCheck('calificacion_chofer', () => client.from('calificacion_chofer').select().limit(1)),
    ];

    final rpcs = <_RpcCheck>[
      _RpcCheck('my_control_id', () => client.rpc('my_control_id')),
      _RpcCheck('my_chofer_id', () => client.rpc('my_chofer_id')),
      _RpcCheck('my_lines', () => client.rpc('my_lines')),
      _RpcCheck('active_vehicles', () => client.rpc('active_vehicles')),
      _RpcCheck('chofer_promedio_calificacion', () => client.rpc(
        'chofer_promedio_calificacion', params: {'p_id_chofer': 1})),
    ];

    for (final c in checks) {
      try {
        await c.run();
        _results.add(_DiagResult(name: c.name, type: 'Tabla', ok: true, message: 'OK'));
      } catch (e) {
        _results.add(_DiagResult(name: c.name, type: 'Tabla', ok: false, message: '$e'));
      }
      if (mounted) setState(() {});
    }

    for (final r in rpcs) {
      try {
        await r.run();
        _results.add(_DiagResult(name: r.name, type: 'RPC', ok: true, message: 'OK'));
      } catch (e) {
        _results.add(_DiagResult(name: r.name, type: 'RPC', ok: false, message: '$e'));
      }
      if (mounted) setState(() {});
    }

    if (mounted) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _results.isEmpty) {
      return const LoadingState(label: 'Ejecutando diagnostico...');
    }
    final ok = _results.where((r) => r.ok).length;
    final fail = _results.where((r) => !r.ok).length;
    return RefreshIndicator(
      onRefresh: _run,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: fail == 0 ? Colors.green.shade50 : Colors.orange.shade50,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(
                    fail == 0 ? Icons.check_circle : Icons.warning,
                    color: fail == 0 ? Colors.green : Colors.orange,
                    size: 32,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          fail == 0
                              ? 'Todo conectado correctamente'
                              : 'Algunos elementos fallaron',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text('$ok OK - $fail fallidos'),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh),
                    onPressed: _run,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          for (final r in _results)
            Card(
              child: ListTile(
                leading: Icon(
                  r.ok ? Icons.check_circle : Icons.error,
                  color: r.ok ? Colors.green : Colors.red,
                ),
                title: Text(r.name),
                subtitle: r.ok
                    ? Text('${r.type} accesible')
                    : Text(
                        r.message,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11),
                      ),
                trailing: Chip(label: Text(r.type)),
              ),
            ),
        ],
      ),
    );
  }
}

class _TableCheck {
  _TableCheck(this.name, this.run);
  final String name;
  final Future<dynamic> Function() run;
}

class _RpcCheck {
  _RpcCheck(this.name, this.run);
  final String name;
  final Future<dynamic> Function() run;
}

class _DiagResult {
  _DiagResult({required this.name, required this.type, required this.ok, required this.message});
  final String name;
  final String type;
  final bool ok;
  final String message;
}
