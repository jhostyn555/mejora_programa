import 'package:flutter/material.dart';

import 'admin_service.dart';
import 'vehiculo_historial.dart';

abstract class HistorialVehiculosDataSource {
  Future<List<VehiculoRegistroHistorial>> cargar();

  Future<Set<int>> cargarIdsConViajes() async => const <int>{};

  Future<List<ViajeHistorialVehiculo>> cargarViajes(int idVehiculo);
}

class _AdminServiceHistorialVehiculosDataSource
    implements HistorialVehiculosDataSource {
  final AdminService _service;

  _AdminServiceHistorialVehiculosDataSource(this._service);

  @override
  Future<List<VehiculoRegistroHistorial>> cargar() =>
      _service.getHistorialVehiculos();

  @override
  Future<Set<int>> cargarIdsConViajes() => _service.getIdsVehiculosConViajes();

  @override
  Future<List<ViajeHistorialVehiculo>> cargarViajes(int idVehiculo) =>
      _service.getViajesVehiculo(idVehiculo);
}

class HistorialVehiculosScreen extends StatefulWidget {
  const HistorialVehiculosScreen({super.key, this.dataSource});

  final HistorialVehiculosDataSource? dataSource;

  @override
  State<HistorialVehiculosScreen> createState() =>
      _HistorialVehiculosScreenState();
}

class _HistorialVehiculosScreenState extends State<HistorialVehiculosScreen> {
  late final HistorialVehiculosDataSource _fuente;
  List<VehiculoRegistroHistorial> _registros = [];
  Set<int> _idsConViajes = const <int>{};
  bool _loading = true;
  String? _error;
  int _cargaId = 0;

  @override
  void initState() {
    super.initState();
    _fuente =
        widget.dataSource ??
        _AdminServiceHistorialVehiculosDataSource(AdminService.instance);
    _cargar();
  }

  Future<void> _cargar() async {
    final cargaId = ++_cargaId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final registros = await _fuente.cargar();
      Set<int> idsConViajes;
      try {
        idsConViajes = await _fuente.cargarIdsConViajes();
      } catch (_) {
        idsConViajes = const <int>{};
      }
      if (!mounted || cargaId != _cargaId) return;
      setState(() {
        _registros = registros;
        _idsConViajes = idsConViajes;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || cargaId != _cargaId) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Historial de vehículos registrados (${_registros.length})',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                'Placa, tipo, marca, modelo y fecha de cada registro',
                style: TextStyle(color: Colors.grey, fontSize: 13),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(child: _cuerpo()),
      ],
    );
  }

  Widget _cuerpo() {
    if (_loading) return const Center(child: CircularProgressIndicator());

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.orange),
              const SizedBox(height: 12),
              const Text('Error al cargar el historial'),
              const SizedBox(height: 8),
              Text(
                'Detalle: $_error',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _cargar,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }

    if (_registros.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.history, size: 56, color: Colors.grey),
            SizedBox(height: 16),
            Text('No hay registros de vehículos'),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _cargar,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _registros.length,
        itemBuilder: (context, i) => _tarjeta(_registros[i]),
      ),
    );
  }

  bool _tieneViajes(VehiculoRegistroHistorial registro) {
    final id = registro.idVehiculo;
    return id != null && _idsConViajes.contains(id);
  }

  Future<void> _abrirViajes(VehiculoRegistroHistorial registro) async {
    final id = registro.idVehiculo;
    if (id == null || !mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => _DialogoViajesVehiculo(
        fuente: _fuente,
        idVehiculo: id,
        placa: registro.placa,
      ),
    );
  }

  Widget _tarjeta(VehiculoRegistroHistorial registro) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: Colors.indigo.withValues(alpha: 0.12),
              child: const Icon(Icons.directions_bus, color: Colors.indigo),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    registro.placa,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${registro.tipo} · ${registro.marca} ${registro.modelo}',
                  ),
                  const SizedBox(height: 2),
                  Text(
                    registro.fecha,
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    registro.chofer,
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
            if (_tieneViajes(registro))
              TextButton.icon(
                key: Key('historial-registro-${registro.placa}'),
                onPressed: () => _abrirViajes(registro),
                icon: const Icon(Icons.history),
                label: const Text('Historial'),
              ),
          ],
        ),
      ),
    );
  }
}

class _DialogoViajesVehiculo extends StatefulWidget {
  const _DialogoViajesVehiculo({
    required this.fuente,
    required this.idVehiculo,
    required this.placa,
  });

  final HistorialVehiculosDataSource fuente;
  final int idVehiculo;
  final String placa;

  @override
  State<_DialogoViajesVehiculo> createState() => _DialogoViajesVehiculoState();
}

class _DialogoViajesVehiculoState extends State<_DialogoViajesVehiculo> {
  late Future<List<ViajeHistorialVehiculo>> _viajes;

  @override
  void initState() {
    super.initState();
    _viajes = widget.fuente.cargarViajes(widget.idVehiculo);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Historial de viajes'),
      content: SizedBox(
        width: double.maxFinite,
        child: FutureBuilder<List<ViajeHistorialVehiculo>>(
          future: _viajes,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Text('Error al cargar los viajes: ${snapshot.error}');
            }
            final viajes = snapshot.data ?? const [];
            if (viajes.isEmpty) {
              return const Text(
                'El chofer no registró viajes para este vehículo.',
              );
            }
            return ListView.separated(
              shrinkWrap: true,
              itemCount: viajes.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final viaje = viajes[i];
                final pasajeros = viaje.pasajeros;
                return ListTile(
                  title: Text(viaje.observacion),
                  subtitle: Text(
                    '${viaje.inicio} → ${viaje.fin}\n'
                    '${pasajeros == null ? 'Sin pasajeros registrados' : '$pasajeros pasajeros'}',
                  ),
                );
              },
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cerrar'),
        ),
      ],
    );
  }
}
