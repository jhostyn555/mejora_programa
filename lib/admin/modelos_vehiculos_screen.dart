import 'package:flutter/material.dart';

import 'admin_service.dart';
import 'modelo_vehiculo.dart';

abstract class ModelosVehiculosDataSource {
  Future<List<ModeloVehiculo>> cargar();

  Future<void> crear({required String nombre, required String marca});

  Future<void> actualizar({
    required int id,
    required String nombre,
    required String marca,
    required bool activo,
  });

  Future<void> actualizarEstado({required int id, required bool activo});

  Future<void> eliminar(int id);
}

class _AdminServiceModelosDataSource implements ModelosVehiculosDataSource {
  final AdminService _service;

  _AdminServiceModelosDataSource(this._service);

  @override
  Future<List<ModeloVehiculo>> cargar() async {
    final filas = await _service.getModelosVehiculo();
    return filas.map(modeloVehiculoDesdeFila).toList();
  }

  @override
  Future<void> crear({required String nombre, required String marca}) =>
      _service.crearModeloVehiculo(nombre: nombre, marca: marca);

  @override
  Future<void> actualizar({
    required int id,
    required String nombre,
    required String marca,
    required bool activo,
  }) => _service.actualizarModeloVehiculo(
    idModelo: id,
    nombre: nombre,
    marca: marca,
    activo: activo,
  );

  @override
  Future<void> actualizarEstado({required int id, required bool activo}) =>
      _service.actualizarEstadoModeloVehiculo(idModelo: id, activo: activo);

  @override
  Future<void> eliminar(int id) => _service.eliminarModeloVehiculo(id);
}

class ModelosVehiculosScreen extends StatefulWidget {
  const ModelosVehiculosScreen({super.key, this.dataSource});

  final ModelosVehiculosDataSource? dataSource;

  @override
  State<ModelosVehiculosScreen> createState() => _ModelosVehiculosScreenState();
}

class _ModelosVehiculosScreenState extends State<ModelosVehiculosScreen> {
  late final ModelosVehiculosDataSource _fuente;
  List<ModeloVehiculo> _modelos = [];
  bool _loading = true;
  bool _saving = false;
  final Set<int> _busyIds = {};
  int _cargaId = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fuente =
        widget.dataSource ??
        _AdminServiceModelosDataSource(AdminService.instance);
    _cargar();
  }

  Future<void> _cargar() async {
    final cargaId = ++_cargaId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final modelos = await _fuente.cargar();
      if (!mounted || cargaId != _cargaId) return;
      setState(() {
        _modelos = modelos;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || cargaId != _cargaId) return;
      setState(() {
        _error = mensajeErrorModeloVehiculo(e);
        _loading = false;
      });
    }
  }

  bool _esDuplicado(String nombre, String marca, {int? idExcluido}) {
    final clave = claveModeloVehiculo(nombre, marca);
    return _modelos.any(
      (m) =>
          m.id != idExcluido && claveModeloVehiculo(m.nombre, m.marca) == clave,
    );
  }

  Future<void> _crear() async {
    if (_saving) return;
    final resultado = await showDialog<_FormularioModelo>(
      context: context,
      builder: (_) => const _ModeloFormDialog(),
    );
    if (resultado == null || !mounted) return;

    if (_esDuplicado(resultado.nombre, resultado.marca)) {
      _mensaje('Ya existe un modelo con el mismo nombre y marca.', error: true);
      return;
    }

    setState(() => _saving = true);
    try {
      await _fuente.crear(nombre: resultado.nombre, marca: resultado.marca);
      if (!mounted) return;
      _mensaje('Modelo "${resultado.nombre}" creado');
      await _cargar();
    } catch (e) {
      if (!mounted) return;
      _mensaje(mensajeErrorModeloVehiculo(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editar(ModeloVehiculo modelo) async {
    if (_saving || _busyIds.contains(modelo.id)) return;
    final resultado = await showDialog<_FormularioModelo>(
      context: context,
      builder: (_) => _ModeloFormDialog(modelo: modelo),
    );
    if (resultado == null || !mounted) return;

    if (_esDuplicado(
      resultado.nombre,
      resultado.marca,
      idExcluido: modelo.id,
    )) {
      _mensaje('Ya existe un modelo con el mismo nombre y marca.', error: true);
      return;
    }

    setState(() => _busyIds.add(modelo.id));
    try {
      await _fuente.actualizar(
        id: modelo.id,
        nombre: resultado.nombre,
        marca: resultado.marca,
        activo: modelo.activo,
      );
      if (!mounted) return;
      _mensaje('Modelo "${resultado.nombre}" actualizado');
      await _cargar();
    } catch (e) {
      if (!mounted) return;
      _mensaje(mensajeErrorModeloVehiculo(e), error: true);
    } finally {
      if (mounted) setState(() => _busyIds.remove(modelo.id));
    }
  }

  Future<void> _cambiarEstado(ModeloVehiculo modelo, bool activo) async {
    if (_saving || _busyIds.contains(modelo.id)) return;
    setState(() => _busyIds.add(modelo.id));
    try {
      await _fuente.actualizarEstado(id: modelo.id, activo: activo);
      if (!mounted) return;
      _mensaje(activo ? 'Modelo activado' : 'Modelo desactivado');
      await _cargar();
    } catch (e) {
      if (!mounted) return;
      _mensaje(mensajeErrorModeloVehiculo(e), error: true);
    } finally {
      if (mounted) setState(() => _busyIds.remove(modelo.id));
    }
  }

  Future<void> _eliminar(ModeloVehiculo modelo) async {
    if (_saving || _busyIds.contains(modelo.id)) return;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar modelo'),
        content: Text(
          '¿Está seguro de eliminar "${modelo.marca} ${modelo.nombre}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;

    setState(() => _busyIds.add(modelo.id));
    try {
      await _fuente.eliminar(modelo.id);
      if (!mounted) return;
      _mensaje('Modelo eliminado');
      await _cargar();
    } catch (e) {
      if (!mounted) return;
      _mensaje(mensajeErrorModeloVehiculo(e), error: true);
    } finally {
      if (mounted) setState(() => _busyIds.remove(modelo.id));
    }
  }

  void _mensaje(String texto, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(texto),
        backgroundColor: error ? Colors.red[700] : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Modelos de vehículos',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Catálogo de marcas y modelos disponibles',
                      style: TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                key: const Key('crear-modelo-button'),
                onPressed: _loading || _saving ? null : _crear,
                icon: const Icon(Icons.add),
                label: const Text('Nuevo modelo'),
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
              const Text('Error al cargar modelos'),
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

    if (_modelos.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.directions_bus, size: 56, color: Colors.grey),
            const SizedBox(height: 16),
            const Text('No hay modelos registrados'),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _crear,
              icon: const Icon(Icons.add),
              label: const Text('Nuevo modelo'),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _cargar,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _modelos.length,
        itemBuilder: (context, i) => _tarjeta(_modelos[i]),
      ),
    );
  }

  Widget _tarjeta(ModeloVehiculo modelo) {
    final ocupado = _saving || _busyIds.contains(modelo.id);
    return Card(
      key: ValueKey(modelo.id),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: (modelo.activo ? Colors.green : Colors.grey)
                  .withValues(alpha: 0.15),
              child: Icon(
                Icons.directions_bus,
                color: modelo.activo ? Colors.green : Colors.grey,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${modelo.marca} ${modelo.nombre}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    modelo.activo ? 'Activo' : 'Inactivo',
                    style: TextStyle(
                      fontSize: 12,
                      color: modelo.activo ? Colors.green : Colors.grey,
                    ),
                  ),
                ],
              ),
            ),
            Switch(
              value: modelo.activo,
              onChanged: ocupado
                  ? null
                  : (valor) => _cambiarEstado(modelo, valor),
            ),
            IconButton(
              icon: const Icon(Icons.edit_outlined, color: Colors.blue),
              tooltip: 'Editar modelo',
              onPressed: ocupado ? null : () => _editar(modelo),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              tooltip: 'Eliminar modelo',
              onPressed: ocupado ? null : () => _eliminar(modelo),
            ),
          ],
        ),
      ),
    );
  }
}

class _FormularioModelo {
  const _FormularioModelo({required this.nombre, required this.marca});

  final String nombre;
  final String marca;
}

class _ModeloFormDialog extends StatefulWidget {
  const _ModeloFormDialog({this.modelo});

  final ModeloVehiculo? modelo;

  @override
  State<_ModeloFormDialog> createState() => _ModeloFormDialogState();
}

class _ModeloFormDialogState extends State<_ModeloFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nombreCtrl;
  late final TextEditingController _marcaCtrl;

  bool get _esEdicion => widget.modelo != null;

  @override
  void initState() {
    super.initState();
    _nombreCtrl = TextEditingController(text: widget.modelo?.nombre ?? '');
    _marcaCtrl = TextEditingController(text: widget.modelo?.marca ?? '');
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _marcaCtrl.dispose();
    super.dispose();
  }

  void _guardar() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      _FormularioModelo(
        nombre: _nombreCtrl.text.trim(),
        marca: _marcaCtrl.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.sizeOf(context).width >= 600;
    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: ancho ? 80 : 16,
        vertical: 24,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: ancho ? 480 : double.infinity),
        child: SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.all(ancho ? 28 : 20),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        _esEdicion ? Icons.edit : Icons.add_circle_outline,
                        color: Colors.indigo,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        _esEdicion ? 'Editar modelo' : 'Nuevo modelo',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    key: const Key('modelo-nombre'),
                    controller: _nombreCtrl,
                    maxLength: 60,
                    decoration: const InputDecoration(
                      labelText: 'Nombre del modelo',
                      hintText: 'Ej. Corolla',
                      border: OutlineInputBorder(),
                    ),
                    validator: validarNombreModelo,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const Key('modelo-marca'),
                    controller: _marcaCtrl,
                    maxLength: 60,
                    decoration: const InputDecoration(
                      labelText: 'Marca',
                      hintText: 'Ej. Toyota',
                      border: OutlineInputBorder(),
                    ),
                    validator: validarMarcaModelo,
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Cancelar'),
                      ),
                      FilledButton.icon(
                        onPressed: _guardar,
                        icon: Icon(_esEdicion ? Icons.save : Icons.add),
                        label: Text(_esEdicion ? 'Guardar' : 'Crear'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
