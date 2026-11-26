import 'package:flutter/material.dart';

import 'cambiar_rol_dialog.dart';
import 'catalogo_vehiculo.dart';
import 'editar_chofer_datos.dart';

Future<bool?> showEditarChoferDialog({
  required BuildContext context,
  required String nombreUsuario,
  required CargarDatosChoferAdmin cargarDatos,
  required GuardarDatosChoferAdmin guardarDatos,
  Future<bool> Function(int idLinea)? cargarVisibilidadMapa,
  Future<void> Function(int idLinea, bool visible)? guardarVisibilidadMapa,
}) {
  return showDialog<bool>(
    context: context,
    builder: (_) => EditarChoferDialog(
      nombreUsuario: nombreUsuario,
      cargarDatos: cargarDatos,
      guardarDatos: guardarDatos,
      cargarVisibilidadMapa: cargarVisibilidadMapa,
      guardarVisibilidadMapa: guardarVisibilidadMapa,
    ),
  );
}

class EditarChoferDialog extends StatefulWidget {
  const EditarChoferDialog({
    super.key,
    required this.nombreUsuario,
    required this.cargarDatos,
    required this.guardarDatos,
    this.cargarVisibilidadMapa,
    this.guardarVisibilidadMapa,
  });

  final String nombreUsuario;
  final CargarDatosChoferAdmin cargarDatos;
  final GuardarDatosChoferAdmin guardarDatos;
  final Future<bool> Function(int idLinea)? cargarVisibilidadMapa;
  final Future<void> Function(int idLinea, bool visible)?
  guardarVisibilidadMapa;

  @override
  State<EditarChoferDialog> createState() => _EditarChoferDialogState();
}

class _EditarChoferDialogState extends State<EditarChoferDialog> {
  final _form = GlobalKey<FormState>();
  final _licencia = TextEditingController();
  final _placa = TextEditingController();
  final _descripcion = TextEditingController();
  final _asientos = TextEditingController();
  DatosChoferCargados? _datos;
  String? _tipo;
  int? _idTipoCatalogo;
  int? _idMarcaCatalogo;
  int? _idModeloCatalogo;
  int? _linea;
  bool _visibleMapa = false;
  bool _cargando = true;
  bool _guardando = false;
  String? _errorCarga;
  String? _errorGuardado;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _licencia.dispose();
    _placa.dispose();
    _descripcion.dispose();
    _asientos.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _errorCarga = null;
    });
    try {
      final datos = await widget.cargarDatos();
      if (!mounted) return;
      _licencia.text = datos.licencia;
      _placa.text = datos.placa;
      _descripcion.text = datos.descripcion;
      _asientos.text = datos.asientos;
      setState(() {
        _datos = datos;
        _tipo = datos.tipo;
        _idTipoCatalogo = datos.idTipoCatalogo;
        _idMarcaCatalogo = datos.idMarcaCatalogo;
        _idModeloCatalogo = datos.idModeloCatalogo;
        _linea = datos.idLinea;
        _cargando = false;
      });
      await _cargarVisibilidad(datos.idLinea);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorCarga = mensajeErrorEditarChofer(e);
        _cargando = false;
      });
    }
  }

  Future<void> _cargarVisibilidad(int? idLinea) async {
    final cargar = widget.cargarVisibilidadMapa;
    if (idLinea == null || cargar == null) {
      if (mounted) setState(() => _visibleMapa = false);
      return;
    }
    try {
      final visible = await cargar(idLinea);
      if (mounted) setState(() => _visibleMapa = visible);
    } catch (_) {
      if (mounted) setState(() => _visibleMapa = false);
    }
  }

  List<TipoVehiculoCatalogo> get _tiposCatalogo =>
      tiposActivos(_datos?.catalogo.tipos ?? const []);

  List<MarcaVehiculoCatalogo> get _marcasCatalogo =>
      marcasActivasPorTipo(_datos?.catalogo.marcas ?? const [], _idTipoCatalogo);

  List<ModeloVehiculoCatalogo> get _modelosCatalogo =>
      modelosActivosPorTipoMarca(
        _datos?.catalogo.modelos ?? const [],
        _idTipoCatalogo,
        _idMarcaCatalogo,
      );

  int? _idTipoPara(String? nombre) {
    if (nombre == null) return null;
    final normalizado = nombre.trim().toLowerCase();
    for (final tipo in _tiposCatalogo) {
      if (tipo.nombre.trim().toLowerCase() == normalizado) return tipo.id;
    }
    return null;
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _guardando = true;
      _errorGuardado = null;
    });
    try {
      await widget.guardarDatos(
        DatosChoferFormulario(
          licencia: _licencia.text.trim(),
          placa: _placa.text.trim().toUpperCase(),
          tipo: _tipo!,
          descripcion: _descripcion.text.trim(),
          asientos: int.parse(_asientos.text.trim()),
          idLinea: _linea!,
          idTipo: _idTipoCatalogo,
          idMarca: _idMarcaCatalogo,
          idModelo: _idModeloCatalogo,
        ),
      );
      final guardarVisibilidad = widget.guardarVisibilidadMapa;
      if (_linea != null && guardarVisibilidad != null) {
        await guardarVisibilidad(_linea!, _visibleMapa);
      }
      if (mounted) {
        setState(() => _guardando = false);
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _errorGuardado = mensajeErrorEditarChofer(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final ancho = size.width >= 700;
    final datos = _datos;
    final lineas = datos == null
        ? const <Map<String, dynamic>>[]
        : datos.lineas.where((fila) => idLineaDeFila(fila) != null).toList();

    return PopScope(
      canPop: !_guardando,
      child: Dialog(
        insetPadding: EdgeInsets.symmetric(
          horizontal: ancho ? 40 : 16,
          vertical: 24,
        ),
        child: ConstrainedBox(
          key: const Key('editar-chofer-dialog'),
          constraints: BoxConstraints(
            maxWidth: ancho ? 560 : double.infinity,
            maxHeight: size.height * 0.9,
          ),
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Datos de chofer de ${widget.nombreUsuario}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),
                  if (_cargando)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  if (_errorCarga != null) ...[
                    Text(_errorCarga!),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: _cargar,
                        child: const Text('Reintentar'),
                      ),
                    ),
                  ],
                  if (!_cargando && _errorCarga == null && datos == null)
                    const Text('No hay datos de chofer disponibles.'),
                  if (!_cargando && datos != null)
                    Form(
                      key: _form,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Edita la licencia y la información del vehículo.',
                          ),
                          const SizedBox(height: 20),
                          TextFormField(
                            key: const Key('editar-chofer-licencia'),
                            controller: _licencia,
                            enabled: !_guardando,
                            maxLength: 50,
                            decoration: const InputDecoration(
                              labelText: 'Licencia de conducir',
                              border: OutlineInputBorder(),
                            ),
                            validator: validarLicenciaAdmin,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            key: const Key('editar-chofer-placa'),
                            controller: _placa,
                            enabled: !_guardando,
                            maxLength: 20,
                            textCapitalization: TextCapitalization.characters,
                            decoration: const InputDecoration(
                              labelText: 'Placa',
                              hintText: 'Ej. 1234-ABC',
                              border: OutlineInputBorder(),
                            ),
                            validator: validarPlacaAdmin,
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            key: const Key('editar-chofer-tipo'),
                            initialValue: _tipo,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Tipo de vehículo',
                              border: OutlineInputBorder(),
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'Trufi',
                                child: Text('Trufi'),
                              ),
                              DropdownMenuItem(
                                value: 'Micro',
                                child: Text('Micro'),
                              ),
                              DropdownMenuItem(
                                value: 'Coaster',
                                child: Text('Coaster'),
                              ),
                            ],
                            onChanged: _guardando
                                ? null
                                : (value) => setState(() {
                                    _tipo = value;
                                    _idTipoCatalogo = _idTipoPara(value);
                                    _idMarcaCatalogo = null;
                                    _idModeloCatalogo = null;
                                  }),
                            validator: validarTipoAdmin,
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<int>(
                            key: const Key('editar-chofer-marca'),
                            initialValue: _idMarcaCatalogo,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Marca del vehículo',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              for (final marca in _marcasCatalogo)
                                DropdownMenuItem<int>(
                                  value: marca.id,
                                  child: Text(marca.nombre),
                                ),
                            ],
                            onChanged: _guardando
                                ? null
                                : (value) => setState(() {
                                    _idMarcaCatalogo = value;
                                    _idModeloCatalogo = null;
                                  }),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<int>(
                            key: const Key('editar-chofer-modelo'),
                            initialValue: _idModeloCatalogo,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Modelo del vehículo',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              for (final modelo in _modelosCatalogo)
                                DropdownMenuItem<int>(
                                  value: modelo.id,
                                  child: Text(modelo.nombre),
                                ),
                            ],
                            onChanged: _guardando
                                ? null
                                : (value) =>
                                      setState(() => _idModeloCatalogo = value),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<int>(
                            key: const Key('editar-chofer-linea'),
                            initialValue: _linea,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Línea de transporte',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              for (final fila in lineas)
                                DropdownMenuItem<int>(
                                  value: idLineaDeFila(fila),
                                  child: Text(
                                    nombreLineaDeFila(fila),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: _guardando
                                ? null
                                : (value) async {
                                    setState(() => _linea = value);
                                    await _cargarVisibilidad(value);
                                  },
                            validator: (value) => value == null
                                ? 'Selecciona una línea activa'
                                : null,
                          ),
                          if (lineas.isEmpty)
                            const Text(
                              'No hay líneas activas. Registra una antes de guardar.',
                            ),
                          if (widget.cargarVisibilidadMapa != null) ...[
                            const SizedBox(height: 12),
                            SwitchListTile(
                              key: const Key('editar-chofer-visible-mapa'),
                              value: _visibleMapa,
                              onChanged: _guardando || _linea == null
                                  ? null
                                  : (value) =>
                                        setState(() => _visibleMapa = value),
                              title: const Text(
                                'Mostrar chofer en el mapa del cliente',
                              ),
                              subtitle: const Text(
                                'Aplica a todas las rutas de la línea seleccionada',
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          TextFormField(
                            key: const Key('editar-chofer-descripcion'),
                            controller: _descripcion,
                            enabled: !_guardando,
                            maxLength: 500,
                            minLines: 2,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'Descripción del vehículo',
                              hintText: 'Marca, modelo, color y detalles',
                              border: OutlineInputBorder(),
                            ),
                            validator: validarDescripcionAdmin,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            key: const Key('editar-chofer-asientos'),
                            controller: _asientos,
                            enabled: !_guardando,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'Asientos para pasajeros',
                              helperText:
                                  'Ocupados actualmente: ${datos.asientosOcupados}',
                              border: const OutlineInputBorder(),
                            ),
                            validator: (value) => validarAsientosAdmin(
                              value,
                              ocupados: datos.asientosOcupados,
                            ),
                          ),
                          if (_errorGuardado != null) ...[
                            const SizedBox(height: 16),
                            Text(
                              _errorGuardado!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  const SizedBox(height: 24),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      TextButton(
                        onPressed: _guardando
                            ? null
                            : () => Navigator.of(context).pop(),
                        child: const Text('Cancelar'),
                      ),
                      FilledButton(
                        key: const Key('editar-chofer-guardar'),
                        onPressed:
                            _guardando || datos == null || _errorCarga != null
                            ? null
                            : _guardar,
                        child: Text(
                          _guardando ? 'Guardando…' : 'Guardar datos',
                        ),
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
