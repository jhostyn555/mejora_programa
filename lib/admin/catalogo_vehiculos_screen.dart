import 'package:flutter/material.dart';

import 'admin_service.dart';
import 'catalogo_vehiculo.dart';

abstract class CatalogoVehiculosDataSource {
  Future<CatalogoVehiculos> cargar();

  Future<void> crearTipo({required String nombre});

  Future<void> crearMarca({required int idTipo, required String nombre});

  Future<void> crearModelo({
    required int idTipo,
    required int idMarca,
    required String nombre,
  });
}

class _AdminServiceCatalogoVehiculosDataSource
    implements CatalogoVehiculosDataSource {
  _AdminServiceCatalogoVehiculosDataSource(this._service);

  final AdminService _service;

  @override
  Future<CatalogoVehiculos> cargar() => _service.getCatalogoVehiculos();

  @override
  Future<void> crearTipo({required String nombre}) =>
      _service.crearTipoVehiculo(nombre);

  @override
  Future<void> crearMarca({required int idTipo, required String nombre}) =>
      _service.crearMarcaVehiculo(idTipo: idTipo, nombre: nombre);

  @override
  Future<void> crearModelo({
    required int idTipo,
    required int idMarca,
    required String nombre,
  }) => _service.crearModeloVehiculoCatalogo(
    idTipo: idTipo,
    idMarca: idMarca,
    nombre: nombre,
  );
}

class CatalogoVehiculosScreen extends StatefulWidget {
  const CatalogoVehiculosScreen({super.key, this.dataSource});

  final CatalogoVehiculosDataSource? dataSource;

  @override
  State<CatalogoVehiculosScreen> createState() =>
      _CatalogoVehiculosScreenState();
}

class _CatalogoVehiculosScreenState extends State<CatalogoVehiculosScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  late final CatalogoVehiculosDataSource _fuente;
  CatalogoVehiculos _catalogo = const CatalogoVehiculos(
    tipos: [],
    marcas: [],
    modelos: [],
  );
  bool _loading = true;
  String? _error;
  int _cargaId = 0;

  @override
  void initState() {
    super.initState();
    _fuente =
        widget.dataSource ??
        _AdminServiceCatalogoVehiculosDataSource(AdminService.instance);
    _tabs = TabController(length: 3, vsync: this);
    _cargar();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    final cargaId = ++_cargaId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final catalogo = await _fuente.cargar();
      if (!mounted || cargaId != _cargaId) return;
      setState(() {
        _catalogo = catalogo;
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
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Catálogo de vehículos',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Tipos, marcas y modelos dependientes',
                      style: TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                key: const Key('crear-catalogo-button'),
                onPressed: _crear,
                icon: const Icon(Icons.add),
                label: const Text('Nuevo'),
              ),
            ],
          ),
        ),
        TabBar(
          controller: _tabs,
          tabs: const [
            Tab(key: Key('catalogo-tab-tipos'), text: 'Tipos'),
            Tab(key: Key('catalogo-tab-marcas'), text: 'Marcas'),
            Tab(key: Key('catalogo-tab-modelos'), text: 'Modelos'),
          ],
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
              const Text('Error al cargar el catálogo'),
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

    return TabBarView(
      controller: _tabs,
      children: [
        _listaTipos(),
        _listaMarcas(),
        _listaModelos(),
      ],
    );
  }

  Widget _listaTipos() {
    if (_catalogo.tipos.isEmpty) return _vacio('No hay tipos de vehículo');
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _catalogo.tipos.length,
      itemBuilder: (context, i) {
        final tipo = _catalogo.tipos[i];
        return ListTile(
          leading: const Icon(Icons.category),
          title: Text(tipo.nombre),
          subtitle: Text(tipo.activo ? 'Activo' : 'Inactivo'),
          trailing: Chip(
            label: Text(tipo.activo ? 'Activo' : 'Inactivo'),
          ),
        );
      },
    );
  }

  Widget _listaMarcas() {
    if (_catalogo.marcas.isEmpty) return _vacio('No hay marcas registradas');
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _catalogo.marcas.length,
      itemBuilder: (context, i) {
        final marca = _catalogo.marcas[i];
        return ListTile(
          leading: const Icon(Icons.branding_watermark),
          title: Text(marca.nombre),
          subtitle: Text(_nombreTipo(marca.idTipo)),
        );
      },
    );
  }

  Widget _listaModelos() {
    if (_catalogo.modelos.isEmpty) return _vacio('No hay modelos registrados');
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _catalogo.modelos.length,
      itemBuilder: (context, i) {
        final modelo = _catalogo.modelos[i];
        return ListTile(
          leading: const Icon(Icons.directions_car),
          title: Text(modelo.nombre),
          subtitle: Text(
            '${_nombreTipo(modelo.idTipo)} · ${_nombreMarca(modelo.idMarca)}',
          ),
        );
      },
    );
  }

  Widget _vacio(String mensaje) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.inbox, size: 56, color: Colors.grey),
        const SizedBox(height: 16),
        Text(mensaje),
      ],
    ),
  );

  String _nombreTipo(int id) => _catalogo.tipos
      .where((tipo) => tipo.id == id)
      .map((tipo) => tipo.nombre)
      .cast<String>()
      .firstWhere((_) => true, orElse: () => 'Tipo $id');

  String _nombreMarca(int id) => _catalogo.marcas
      .where((marca) => marca.id == id)
      .map((marca) => marca.nombre)
      .cast<String>()
      .firstWhere((_) => true, orElse: () => 'Marca $id');

  Future<void> _crear() async {
    final tab = _tabs.index;
    final resultado = await _mostrarDialogo(tab);
    if (resultado == null || !mounted) return;

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      switch (tab) {
        case 0:
          await _fuente.crearTipo(nombre: resultado.nombre);
        case 1:
          await _fuente.crearMarca(
            idTipo: resultado.idTipo!,
            nombre: resultado.nombre,
          );
        default:
          await _fuente.crearModelo(
            idTipo: resultado.idTipo!,
            idMarca: resultado.idMarca!,
            nombre: resultado.nombre,
          );
      }
      await _cargar();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<_CatalogoFormResult?> _mostrarDialogo(int tab) {
    final formKey = GlobalKey<FormState>();
    final nombreController = TextEditingController();
    final tipos = tiposActivos(_catalogo.tipos);
    int? idTipo = tipos.isEmpty ? null : tipos.first.id;
    int? idMarca;

    return showDialog<_CatalogoFormResult>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            final marcas = marcasActivasPorTipo(_catalogo.marcas, idTipo);
            idMarca ??= marcas.isEmpty ? null : marcas.first.id;

            return AlertDialog(
              title: Text(
                switch (tab) {
                  0 => 'Nuevo tipo de vehículo',
                  1 => 'Nueva marca',
                  _ => 'Nuevo modelo',
                },
              ),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      key: const Key('catalogo-nombre'),
                      controller: nombreController,
                      decoration: InputDecoration(
                        labelText: switch (tab) {
                          0 => 'Tipo',
                          1 => 'Marca',
                          _ => 'Modelo',
                        },
                      ),
                      validator: (valor) {
                        final texto = valor?.trim() ?? '';
                        if (texto.isEmpty) return 'Ingrese el nombre';
                        if (texto.length < 2) return 'Mínimo 2 caracteres';
                        return null;
                      },
                    ),
                    if (tab >= 1)
                      DropdownButtonFormField<int>(
                        key: const Key('catalogo-tipo-dropdown'),
                        initialValue: idTipo,
                        decoration: const InputDecoration(labelText: 'Tipo'),
                        items: [
                          for (final tipo in tipos)
                            DropdownMenuItem<int>(
                              value: tipo.id,
                              child: Text(tipo.nombre),
                            ),
                        ],
                        onChanged: (valor) {
                          setStateDialog(() {
                            idTipo = valor;
                            idMarca = null;
                          });
                        },
                        validator: (valor) =>
                            valor == null ? 'Seleccione el tipo' : null,
                      ),
                    if (tab == 2)
                      DropdownButtonFormField<int>(
                        key: const Key('catalogo-marca-dropdown'),
                        initialValue: idMarca,
                        decoration: const InputDecoration(labelText: 'Marca'),
                        items: [
                          for (final marca in marcas)
                            DropdownMenuItem<int>(
                              value: marca.id,
                              child: Text(marca.nombre),
                            ),
                        ],
                        onChanged: (valor) {
                          setStateDialog(() => idMarca = valor);
                        },
                        validator: (valor) =>
                            valor == null ? 'Seleccione la marca' : null,
                      ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: () {
                    if (!formKey.currentState!.validate()) return;
                    Navigator.of(context).pop(
                      _CatalogoFormResult(
                        nombre: nombreController.text.trim(),
                        idTipo: idTipo,
                        idMarca: idMarca,
                      ),
                    );
                  },
                  child: const Text('Crear'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _CatalogoFormResult {
  const _CatalogoFormResult({
    required this.nombre,
    required this.idTipo,
    required this.idMarca,
  });

  final String nombre;
  final int? idTipo;
  final int? idMarca;
}
