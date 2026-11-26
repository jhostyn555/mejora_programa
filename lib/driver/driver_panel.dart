import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../admin/catalogo_vehiculo.dart';
import 'driver_service.dart';

String driverError(Object error) {
  if (error is PostgrestException) {
    if (error.code == '23505') {
      return 'Esa placa o licencia ya está registrada. Revisa los datos.';
    }
    return error.message;
  }
  if (error is StateError) return error.message;
  return 'No se pudo completar la operación. Revisa tu conexión e inténtalo otra vez.';
}

int? _enteroDriver(Object? valor) {
  if (valor is int) return valor;
  if (valor is num) return valor.toInt();
  if (valor is String) return int.tryParse(valor.trim());
  return null;
}

CatalogoVehiculos catalogoDesdeDatosDriver(Object? valor) {
  if (valor is CatalogoVehiculos) return valor;
  if (valor is! Map) {
    return const CatalogoVehiculos(tipos: [], marcas: [], modelos: []);
  }
  final mapa = Map<String, dynamic>.from(valor);
  return catalogoVehiculosDesdeRespuesta(
    tipos: (mapa['tipos'] as List?) ?? const [],
    marcas: (mapa['marcas'] as List?) ?? const [],
    modelos: (mapa['modelos'] as List?) ?? const [],
  );
}

class DriverPanel extends StatefulWidget {
  const DriverPanel({super.key, this.service});
  final DriverService? service;

  @override
  State<DriverPanel> createState() => _DriverPanelState();
}

class _DriverPanelState extends State<DriverPanel> {
  late final _service = widget.service ?? DriverService();
  late Future<Map<String, dynamic>> _data = _service.load();
  late Future<String?> _qr = _service.qrUrl();
  bool _busy = false;
  bool _uploading = false;

  Future<void> _refresh() async {
    final next = _service.load();
    setState(() {
      _data = next;
      _qr = _service.qrUrl();
    });
    try {
      await next;
    } catch (_) {
      /* FutureBuilder muestra el error. */
    }
  }

  void _message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> _seats(int delta) async {
    setState(() => _busy = true);
    try {
      await _service.changeSeats(delta);
      if (mounted) await _refresh();
    } catch (e) {
      _message(driverError(e));
      if (mounted) await _refresh();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit(Map<String, dynamic> data) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _VehicleForm(service: _service, data: data),
    );
    if (saved == true && mounted) {
      _message('Tus datos se guardaron correctamente.');
      await _refresh();
    }
  }

  Future<void> _upload() async {
    setState(() => _uploading = true);
    try {
      final uploaded = await _service.pickAndUploadQr();
      if (uploaded && mounted) {
        setState(() => _qr = _service.qrUrl());
        _message('QR actualizado.');
      }
    } catch (e) {
      _message(driverError(e));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.directions_bus_rounded,
                          color: colors.onPrimaryContainer,
                          size: 36,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Mi panel de chofer',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: colors.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Tu vehículo, tus asientos y tu QR de pago en un solo lugar.',
                          style: TextStyle(color: colors.onPrimaryContainer),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  FutureBuilder<Map<String, dynamic>>(
                    future: _data,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done &&
                          !snapshot.hasData) {
                        return const Padding(
                          padding: EdgeInsets.all(40),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      if (snapshot.hasError) {
                        return _card(
                          'No pudimos cargar tus datos',
                          Icons.cloud_off,
                          [
                            Text(driverError(snapshot.error!)),
                            TextButton(
                              onPressed: _refresh,
                              child: const Text('Reintentar'),
                            ),
                          ],
                        );
                      }
                      final data = snapshot.data!;
                      final vehicle = data['vehicle'] as Map<String, dynamic>?;
                      final license = data['licencia'] as String? ?? '';
                      if (vehicle == null) {
                        return _card(
                          'Completa tu registro',
                          Icons.assignment_outlined,
                          [
                            const Text(
                              'Tu cuenta ya es de chofer. Registra tu licencia y vehículo para comenzar.',
                            ),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              onPressed: () => _edit(data),
                              icon: const Icon(Icons.add),
                              label: const Text('Registrar mi vehículo'),
                            ),
                          ],
                        );
                      }
                      final total = vehicle['asientos_totales'] as int?;
                      final occupied =
                          vehicle['asientos_ocupados'] as int? ?? 0;
                      final ready =
                          total != null &&
                          vehicle['tipo_vehiculo'] != null &&
                          !license.startsWith('AUTO-');
                      final lines = (data['lines'] as List)
                          .cast<Map<String, dynamic>>();
                      final line = lines
                          .where((l) => l['id_linea'] == vehicle['id_linea'])
                          .firstOrNull;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _card('Mi vehículo', Icons.airport_shuttle_outlined, [
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                Chip(
                                  label: Text(
                                    vehicle['tipo_vehiculo'] as String? ??
                                        'Tipo pendiente',
                                  ),
                                ),
                                Chip(
                                  label: Text(
                                    vehicle['placa'] as String? ?? 'Sin placa',
                                  ),
                                ),
                                if (line != null)
                                  Chip(
                                    label: Text(
                                      line['nombre_linea'].toString(),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              vehicle['descripcion'] as String? ??
                                  'Añade una descripción de tu vehículo.',
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Licencia: ${license.startsWith('AUTO-') ? 'Pendiente de registrar' : license}',
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: _busy ? null : () => _edit(data),
                              icon: const Icon(Icons.edit_outlined),
                              label: Text(
                                ready
                                    ? 'Editar mis datos'
                                    : 'Completar mis datos',
                              ),
                            ),
                          ]),
                          const SizedBox(height: 16),
                          _card('Control de asientos', Icons.event_seat_outlined, [
                            if (total == null) ...[
                              const Text(
                                'Registra la capacidad del vehículo para controlar los asientos.',
                              ),
                            ] else ...[
                              LayoutBuilder(
                                builder: (context, constraints) => Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    _stat(
                                      'Totales',
                                      total,
                                      colors.surfaceContainerHighest,
                                      constraints.maxWidth,
                                    ),
                                    _stat(
                                      'Disponibles',
                                      total - occupied,
                                      colors.primaryContainer,
                                      constraints.maxWidth,
                                    ),
                                    _stat(
                                      'Ocupados',
                                      occupied,
                                      colors.secondaryContainer,
                                      constraints.maxWidth,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: LinearProgressIndicator(
                                  value: occupied / total,
                                  minHeight: 8,
                                  semanticsLabel:
                                      '$occupied de $total asientos ocupados',
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                occupied == total
                                    ? 'Vehículo lleno'
                                    : 'Hay ${total - occupied} asientos disponibles',
                              ),
                              const SizedBox(height: 16),
                              Wrap(
                                spacing: 12,
                                runSpacing: 12,
                                children: [
                                  FilledButton.icon(
                                    onPressed: _busy || occupied >= total
                                        ? null
                                        : () => _seats(1),
                                    icon: const Icon(Icons.add),
                                    label: const Text('Sube pasajero'),
                                  ),
                                  FilledButton.tonalIcon(
                                    onPressed: _busy || occupied <= 0
                                        ? null
                                        : () => _seats(-1),
                                    icon: const Icon(Icons.remove),
                                    label: const Text('Baja pasajero'),
                                  ),
                                ],
                              ),
                              if (_busy)
                                const Padding(
                                  padding: EdgeInsets.only(top: 12),
                                  child: LinearProgressIndicator(),
                                ),
                            ],
                          ]),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  _card('Mi QR de pago', Icons.qr_code_2, [
                    const Text(
                      'Muestra tu QR a los pasajeros para recibir el pago.',
                    ),
                    const SizedBox(height: 16),
                    FutureBuilder<String?>(
                      future: _qr,
                      builder: (context, snap) {
                        if (snap.connectionState != ConnectionState.done) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        if (snap.hasError) {
                          return Column(
                            children: [
                              const Text('No se pudo cargar el QR.'),
                              TextButton(
                                onPressed: () =>
                                    setState(() => _qr = _service.qrUrl()),
                                child: const Text('Reintentar QR'),
                              ),
                            ],
                          );
                        }
                        if (snap.data == null) {
                          return Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: colors.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Column(
                              children: [
                                Icon(Icons.qr_code_2, size: 64),
                                SizedBox(height: 8),
                                Text('Aún no subiste tu QR'),
                              ],
                            ),
                          );
                        }
                        return Center(
                          child: Container(
                            color: Colors.white,
                            padding: const EdgeInsets.all(12),
                            child: Image.network(
                              snap.data!,
                              height: 240,
                              width: 240,
                              fit: BoxFit.contain,
                              semanticLabel: 'QR de pago del chofer',
                              errorBuilder: (_, error, stack) => const SizedBox(
                                height: 80,
                                child: Center(
                                  child: Text('No se pudo mostrar la imagen'),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: _uploading ? null : _upload,
                      icon: const Icon(Icons.upload_outlined),
                      label: Text(
                        _uploading ? 'Subiendo imagen…' : 'Subir o cambiar QR',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'PNG, JPG o WebP · Máximo 5 MB. Verifica que el QR se lea con claridad.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ]),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: _busy ? null : _refresh,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Actualizar panel'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(String title, IconData icon, List<Widget> children) => Card(
    margin: EdgeInsets.zero,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    ),
  );

  Widget _stat(String label, int value, Color color, double width) => Container(
    width: width < 250 ? width : (width - 16) / 3,
    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      children: [
        Text(
          '$value',
          style: Theme.of(
            context,
          ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        Text(label, textAlign: TextAlign.center),
      ],
    ),
  );
}

class _VehicleForm extends StatefulWidget {
  const _VehicleForm({required this.service, required this.data});
  final DriverService service;
  final Map<String, dynamic> data;
  @override
  State<_VehicleForm> createState() => _VehicleFormState();
}

class _VehicleFormState extends State<_VehicleForm> {
  final _form = GlobalKey<FormState>();
  late final Map<String, dynamic> _vehicle =
      widget.data['vehicle'] as Map<String, dynamic>? ?? {};
  late final _license = TextEditingController(
    text: (widget.data['licencia'] as String? ?? '').startsWith('AUTO-')
        ? ''
        : widget.data['licencia'] as String?,
  );
  late final _plate = TextEditingController(text: _vehicle['placa'] as String?);
  late final _description = TextEditingController(
    text: _vehicle['descripcion'] as String?,
  );
  late final _seats = TextEditingController(
    text: _vehicle['asientos_totales']?.toString(),
  );
  late final CatalogoVehiculos _catalogo = catalogoDesdeDatosDriver(
    widget.data['catalogo'],
  );
  late String? _type = _vehicle['tipo_vehiculo'] as String?;
  late int? _idTipo = _enteroDriver(_vehicle['id_tipo_vehiculo']);
  late int? _idMarca = _enteroDriver(_vehicle['id_marca_vehiculo']);
  late int? _idModelo = _enteroDriver(_vehicle['id_modelo_vehiculo']);
  late final _lines = (widget.data['lines'] as List)
      .cast<Map<String, dynamic>>();
  late int? _line = _lines.any((l) => l['id_linea'] == _vehicle['id_linea'])
      ? _vehicle['id_linea'] as int?
      : null;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _license.dispose();
    _plate.dispose();
    _description.dispose();
    _seats.dispose();
    super.dispose();
  }

  List<MarcaVehiculoCatalogo> get _marcas =>
      marcasActivasPorTipo(_catalogo.marcas, _idTipo);

  List<ModeloVehiculoCatalogo> get _modelos => modelosActivosPorTipoMarca(
    _catalogo.modelos,
    _idTipo,
    _idMarca,
  );

  int? _idTipoPara(String? nombre) {
    if (nombre == null) return null;
    final normalizado = nombre.trim().toLowerCase();
    for (final tipo in tiposActivos(_catalogo.tipos)) {
      if (tipo.nombre.trim().toLowerCase() == normalizado) return tipo.id;
    }
    return null;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.save(
        license: _license.text,
        plate: _plate.text,
        type: _type!,
        description: _description.text,
        seats: int.parse(_seats.text.trim()),
        lineId: _line!,
        idTipo: _idTipo,
        idMarca: _idMarca,
        idModelo: _idModelo,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = driverError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: const Text('Mis datos de chofer'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Completa tu licencia y la información de tu vehículo.',
                ),
                const SizedBox(height: 20),
                TextFormField(
                  key: const Key('driver-licencia'),
                  controller: _license,
                  enabled: !_saving,
                  maxLength: 50,
                  decoration: const InputDecoration(
                    labelText: 'Licencia de conducir',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      v == null ||
                          v.trim().isEmpty ||
                          v.trim().toUpperCase().startsWith('AUTO-')
                      ? 'Escribe tu licencia real'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('driver-placa'),
                  controller: _plate,
                  enabled: !_saving,
                  maxLength: 20,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Placa',
                    hintText: 'Ej. 1234-ABC',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Escribe la placa' : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: const Key('driver-tipo'),
                  initialValue: _type,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Tipo de vehículo',
                    border: OutlineInputBorder(),
                  ),
                  items: ['Trufi', 'Micro', 'Coaster']
                      .map(
                        (type) =>
                            DropdownMenuItem(value: type, child: Text(type)),
                      )
                      .toList(),
                  onChanged: _saving
                      ? null
                      : (v) => setState(() {
                          _type = v;
                          _idTipo = _idTipoPara(v);
                          _idMarca = null;
                          _idModelo = null;
                        }),
                  validator: (v) =>
                      v == null ? 'Selecciona el tipo de vehículo' : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  key: const Key('driver-marca'),
                  initialValue: _idMarca,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Marca del vehículo',
                    border: OutlineInputBorder(),
                  ),
                  items: _marcas
                      .map(
                        (marca) => DropdownMenuItem<int>(
                          value: marca.id,
                          child: Text(marca.nombre),
                        ),
                      )
                      .toList(),
                  onChanged: _saving
                      ? null
                      : (v) => setState(() {
                          _idMarca = v;
                          _idModelo = null;
                        }),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  key: const Key('driver-modelo'),
                  initialValue: _idModelo,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Modelo del vehículo',
                    border: OutlineInputBorder(),
                  ),
                  items: _modelos
                      .map(
                        (modelo) => DropdownMenuItem<int>(
                          value: modelo.id,
                          child: Text(modelo.nombre),
                        ),
                      )
                      .toList(),
                  onChanged: _saving
                      ? null
                      : (v) => setState(() => _idModelo = v),
                ),
                const SizedBox(height: 20),
                DropdownButtonFormField<int>(
                  key: const Key('driver-linea'),
                  initialValue: _line,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Línea de transporte',
                    border: OutlineInputBorder(),
                  ),
                  items: _lines
                      .map(
                        (l) => DropdownMenuItem(
                          value: l['id_linea'] as int,
                          child: Text(
                            l['nombre_linea'].toString(),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: _saving ? null : (v) => setState(() => _line = v),
                  validator: (v) =>
                      v == null ? 'Selecciona una línea activa' : null,
                ),
                if (_lines.isEmpty)
                  const Text(
                    'No hay líneas activas. Pide al administrador que registre una.',
                  ),
                const SizedBox(height: 20),
                TextFormField(
                  key: const Key('driver-descripcion'),
                  controller: _description,
                  enabled: !_saving,
                  maxLength: 500,
                  minLines: 2,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Descripción del vehículo',
                    hintText:
                        'Marca, modelo, color y detalles para identificarlo',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Describe tu vehículo'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('driver-asientos'),
                  controller: _seats,
                  enabled: !_saving,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Asientos para pasajeros',
                    helperText: 'No incluyas el asiento del chofer.',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) {
                    final seats = int.tryParse(v?.trim() ?? '');
                    if (seats == null || seats < 1 || seats > 100) {
                      return 'Ingresa entre 1 y 100 asientos';
                    }
                    if (seats < (_vehicle['asientos_ocupados'] as int? ?? 0)) {
                      return 'Hay más pasajeros que la capacidad indicada';
                    }
                    return null;
                  },
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Guardando…' : 'Guardar datos'),
        ),
      ],
    ),
  );
}
