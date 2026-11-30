import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:trufi/control/tarifas_linea/historial_tarifas_por_linea_view.dart';
import 'package:trufi/control/tarifas_linea/tarifa_distancia_campos.dart';
import 'package:trufi/control/tarifas_linea/tarifa_distancia_modelo.dart';
import 'package:trufi/control/tarifas_linea/tarifa_linea_modelo.dart';
import 'package:trufi/control/tarifas_linea/tarifa_linea_repositorio.dart';
import 'package:trufi/control/tarifas_linea/tarifa_linea_service.dart';
import 'package:trufi/control/tarifas_linea/tarifas_por_linea_view.dart';

import 'admin_service.dart';

abstract class TarifasRepositorio {
  Future<List<Map<String, dynamic>>> getTarifas();

  Future<void> crearTarifa({
    required String tipo,
    required double monto,
    String? descripcion,
    ConfigTarifaDistancia? distancia,
  });

  Future<void> actualizarTarifa({
    required int idTarifa,
    required double monto,
    String? tipo,
    String? descripcion,
    bool? activo,
    ConfigTarifaDistancia? distancia,
  });

  Future<void> eliminarTarifa(int idTarifa);
}

class _AdminServiceTarifasRepositorio implements TarifasRepositorio {
  final AdminService _service = AdminService.instance;

  @override
  Future<List<Map<String, dynamic>>> getTarifas() => _service.getTarifas();

  @override
  Future<void> crearTarifa({
    required String tipo,
    required double monto,
    String? descripcion,
    ConfigTarifaDistancia? distancia,
  }) => _service.crearTarifa(
    tipo: tipo,
    monto: monto,
    descripcion: descripcion,
    distancia: distancia,
  );

  @override
  Future<void> actualizarTarifa({
    required int idTarifa,
    required double monto,
    String? tipo,
    String? descripcion,
    bool? activo,
    ConfigTarifaDistancia? distancia,
  }) => _service.actualizarTarifa(
    idTarifa: idTarifa,
    monto: monto,
    tipo: tipo,
    descripcion: descripcion,
    activo: activo,
    distancia: distancia,
  );

  @override
  Future<void> eliminarTarifa(int idTarifa) =>
      _service.eliminarTarifa(idTarifa);
}

// ---------------------------------------------------------------------------
// Modelo ligero de tarifa para la pantalla
// ---------------------------------------------------------------------------

class _TarifaItem {
  const _TarifaItem({
    required this.id,
    required this.tipo,
    required this.monto,
    required this.descripcion,
    required this.activo,
    required this.updatedAt,
    this.distancia = ConfigTarifaDistancia.desactivada,
  });

  factory _TarifaItem.fromRow(Map<String, dynamic> row) => _TarifaItem(
    id: row['id_tarifa'] as int,
    tipo: row['tipo'] as String? ?? '',
    monto: (row['monto'] as num? ?? 0).toDouble(),
    descripcion: row['descripcion'] as String? ?? '',
    activo: row['activo'] == true,
    updatedAt: row['updated_at'] as String? ?? '',
    distancia: ConfigTarifaDistancia.fromRow(row),
  );

  final int id;
  final String tipo;
  final double monto;
  final String descripcion;
  final bool activo;
  final String updatedAt;
  final ConfigTarifaDistancia distancia;
}

// ---------------------------------------------------------------------------
// Pantalla principal
// ---------------------------------------------------------------------------

/// Pantalla de tarifas con CRUD completo (crear, editar, activar/desactivar
/// y eliminar).
class TarifasScreen extends StatefulWidget {
  const TarifasScreen({
    super.key,
    this.repositorio,
    this.tarifasPorLineaRepositorio,
  });

  final TarifasRepositorio? repositorio;
  final TarifasPorLineaRepositorio? tarifasPorLineaRepositorio;

  @override
  State<TarifasScreen> createState() => _TarifasScreenState();
}

class _TarifasScreenState extends State<TarifasScreen> {
  late final TarifasRepositorio _repositorio;
  late final TarifasPorLineaRepositorio _tarifasPorLineaRepositorio;

  List<_TarifaItem> _tarifas = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _repositorio = widget.repositorio ?? _AdminServiceTarifasRepositorio();
    _tarifasPorLineaRepositorio =
        widget.tarifasPorLineaRepositorio ??
        SupabaseTarifasPorLineaRepositorio();
    _cargar();
  }

  // -------------------------------------------------------------------------
  // Carga de datos
  // -------------------------------------------------------------------------

  Future<void> _cargar() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await _repositorio.getTarifas();
      if (!mounted) return;
      setState(() {
        _tarifas = rows.map(_TarifaItem.fromRow).toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  // -------------------------------------------------------------------------
  // Acciones CRUD
  // -------------------------------------------------------------------------

  Future<void> _crear() async {
    final resultado = await showDialog<_TarifaFormResultado>(
      context: context,
      builder: (_) => const _TarifaFormDialog(),
    );
    if (resultado == null || !mounted) return;

    try {
      await _repositorio.crearTarifa(
        tipo: resultado.tipo,
        monto: resultado.monto,
        descripcion: resultado.descripcion.trim().isEmpty
            ? null
            : resultado.descripcion,
        distancia: resultado.distancia,
      );
      if (!mounted) return;
      _mostrarSnack('Tarifa "${resultado.tipo}" creada');
      _cargar();
    } catch (e) {
      if (!mounted) return;
      _mostrarSnack('Error al crear tarifa: $e', error: true);
    }
  }

  Future<void> _editar(_TarifaItem tarifa) async {
    final resultado = await showDialog<_TarifaFormResultado>(
      context: context,
      builder: (_) => _TarifaFormDialog(tarifa: tarifa),
    );
    if (resultado == null || !mounted) return;

    try {
      await _repositorio.actualizarTarifa(
        idTarifa: tarifa.id,
        monto: resultado.monto,
        tipo: resultado.tipo,
        descripcion: resultado.descripcion.trim().isEmpty
            ? null
            : resultado.descripcion,
        activo: tarifa.activo,
        distancia: resultado.distancia,
      );
      if (!mounted) return;
      _mostrarSnack('Tarifa "${resultado.tipo}" actualizada');
      _cargar();
    } catch (e) {
      if (!mounted) return;
      _mostrarSnack('Error al actualizar tarifa: $e', error: true);
    }
  }

  Future<void> _toggleActivo(_TarifaItem tarifa, bool nuevoValor) async {
    try {
      await _repositorio.actualizarTarifa(
        idTarifa: tarifa.id,
        monto: tarifa.monto,
        tipo: tarifa.tipo,
        descripcion: tarifa.descripcion.isEmpty ? null : tarifa.descripcion,
        activo: nuevoValor,
        distancia: tarifa.distancia,
      );
      if (!mounted) return;
      _mostrarSnack(nuevoValor ? 'Tarifa activada' : 'Tarifa desactivada');
      _cargar();
    } catch (e) {
      if (!mounted) return;
      _mostrarSnack('Error al cambiar estado: $e', error: true);
    }
  }

  Future<void> _eliminar(_TarifaItem tarifa) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar tarifa'),
        content: Text(
          '¿Está seguro de eliminar la tarifa "${tarifa.tipo}"?\n'
          'Esta acción no se puede deshacer.',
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

    try {
      await _repositorio.eliminarTarifa(tarifa.id);
      if (!mounted) return;
      _mostrarSnack('Tarifa "${tarifa.tipo}" eliminada');
      _cargar();
    } catch (e) {
      if (!mounted) return;
      _mostrarSnack('Error al eliminar tarifa: $e', error: true);
    }
  }

  void _abrirTarifasPorLinea() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            TarifasPorLineaView(repositorio: _tarifasPorLineaRepositorio),
      ),
    );
  }

  void _abrirHistorialPorLinea() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HistorialTarifasPorLineaView(
          repositorio: _tarifasPorLineaRepositorio,
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Helpers
  // -------------------------------------------------------------------------

  void _mostrarSnack(String mensaje, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: error ? Colors.red[700] : null,
      ),
    );
  }

  String _formatoFecha(String iso) {
    if (iso.isEmpty) return '';
    try {
      final dt = DateTime.parse(iso).toLocal();
      return '${dt.day.toString().padLeft(2, '0')}/'
          '${dt.month.toString().padLeft(2, '0')}/'
          '${dt.year}  '
          '${dt.hour.toString().padLeft(2, '0')}:'
          '${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return iso;
    }
  }

  // -------------------------------------------------------------------------
  // Build
  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // --- Cabecera ---
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              const SizedBox(
                width: 260,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tarifas de viaje',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Gestión de tarifas para clientes',
                      style: TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                  ],
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    key: const Key('tarifas-por-linea'),
                    onPressed: _abrirTarifasPorLinea,
                    icon: const Icon(Icons.route),
                    label: const Text('Tarifas por línea'),
                  ),
                  TextButton.icon(
                    key: const Key('tarifas-historial-lineas'),
                    onPressed: _abrirHistorialPorLinea,
                    icon: const Icon(Icons.history),
                    label: const Text('Historial de líneas'),
                  ),
                  FilledButton.icon(
                    key: const Key('tarifas-nueva'),
                    onPressed: _loading ? null : _crear,
                    icon: const Icon(Icons.add),
                    label: const Text('Nueva tarifa'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Divider(height: 1),

        // --- Contenido ---
        Expanded(child: _buildBody()),
      ],
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        key: const Key('tarifas-error'),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.orange),
              const SizedBox(height: 12),
              Text(
                'Error al cargar tarifas',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                'Nota: ejecute supabase/create_tarifa_table.sql en el SQL '
                'Editor de Supabase para crear la tabla de tarifas.\n\n'
                'Detalle: $_error',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const Key('tarifas-reintentar'),
                onPressed: _cargar,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }

    if (_tarifas.isEmpty) {
      return Center(
        key: const Key('tarifas-vacio'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.attach_money, size: 56, color: Colors.grey),
            const SizedBox(height: 16),
            const Text(
              'No hay tarifas registradas',
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 8),
            const Text(
              'Crea la primera tarifa pulsando "Nueva tarifa".',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _crear,
              icon: const Icon(Icons.add),
              label: const Text('Nueva tarifa'),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _cargar,
      child: ListView.builder(
        key: const Key('tarifas-lista'),
        padding: const EdgeInsets.all(16),
        itemCount: _tarifas.length,
        itemBuilder: (context, i) => _buildCard(_tarifas[i]),
      ),
    );
  }

  Widget _buildCard(_TarifaItem tarifa) {
    final colorEstado = tarifa.activo ? Colors.green : Colors.grey;
    final ultimaActualizacion = _formatoFecha(tarifa.updatedAt);

    return Card(
      key: Key('tarifas-item-${tarifa.id}'),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            // Ícono circular con color de estado
            CircleAvatar(
              backgroundColor: colorEstado.withValues(alpha: 0.15),
              child: Icon(Icons.attach_money, color: colorEstado),
            ),
            const SizedBox(width: 16),

            // Info principal
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        tarifa.tipo.isEmpty ? 'Sin tipo' : tarifa.tipo,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _badgeEstado(tarifa.activo),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Bs. ${tarifa.monto.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (tarifa.distancia.porDistancia) ...[
                    const SizedBox(height: 4),
                    Container(
                      key: Key('tarifas-distancia-${tarifa.id}'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.indigo.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        tarifa.distancia.resumen,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.indigo,
                        ),
                      ),
                    ),
                  ],
                  if (tarifa.descripcion.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      tarifa.descripcion,
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                  ],
                  if (ultimaActualizacion.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Última actualización: $ultimaActualizacion',
                      style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                    ),
                  ],
                ],
              ),
            ),

            // Acciones
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Switch(
                  key: Key('tarifas-activo-${tarifa.id}'),
                  value: tarifa.activo,
                  onChanged: (val) => _toggleActivo(tarifa, val),
                  thumbIcon: WidgetStateProperty.resolveWith<Icon?>((states) {
                    if (states.contains(WidgetState.selected)) {
                      return const Icon(Icons.check, size: 14);
                    }
                    return const Icon(Icons.close, size: 14);
                  }),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      key: Key('tarifas-editar-${tarifa.id}'),
                      icon: const Icon(Icons.edit_outlined, color: Colors.blue),
                      tooltip: 'Editar tarifa',
                      onPressed: () => _editar(tarifa),
                    ),
                    IconButton(
                      key: Key('tarifas-eliminar-${tarifa.id}'),
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      tooltip: 'Eliminar tarifa',
                      onPressed: () => _eliminar(tarifa),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _badgeEstado(bool activo) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: activo
            ? Colors.green.withValues(alpha: 0.15)
            : Colors.grey.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: activo ? Colors.green : Colors.grey,
          width: 0.8,
        ),
      ),
      child: Text(
        activo ? 'Activa' : 'Inactiva',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: activo ? Colors.green[700] : Colors.grey[600],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Diálogo de creación / edición
// ---------------------------------------------------------------------------

class _TarifaFormResultado {
  const _TarifaFormResultado({
    required this.tipo,
    required this.monto,
    required this.descripcion,
    this.distancia = ConfigTarifaDistancia.desactivada,
  });

  final String tipo;
  final double monto;
  final String descripcion;
  final ConfigTarifaDistancia distancia;
}

class _TarifaFormDialog extends StatefulWidget {
  /// Si [tarifa] es nulo se muestra el formulario de creación;
  /// si es distinto de nulo se muestra el de edición.
  const _TarifaFormDialog({this.tarifa});

  final _TarifaItem? tarifa;

  @override
  State<_TarifaFormDialog> createState() => _TarifaFormDialogState();
}

class _TarifaFormDialogState extends State<_TarifaFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _tipoCtrl;
  late final TextEditingController _montoCtrl;
  late final TextEditingController _descCtrl;
  late ConfigTarifaDistancia _distancia;

  bool _guardando = false;

  bool get _esEdicion => widget.tarifa != null;

  // Tipos de tarifa predefinidos para sugerir
  static const _tiposSugeridos = [
    'normal',
    'estudiante',
    'tercera_edad',
    'discapacitado',
  ];

  @override
  void initState() {
    super.initState();
    final t = widget.tarifa;
    _tipoCtrl = TextEditingController(text: t?.tipo ?? '');
    _montoCtrl = TextEditingController(
      text: t != null ? t.monto.toStringAsFixed(2) : '',
    );
    _descCtrl = TextEditingController(text: t?.descripcion ?? '');
    _distancia = t?.distancia ?? ConfigTarifaDistancia.desactivada;
  }

  @override
  void dispose() {
    _tipoCtrl.dispose();
    _montoCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _guardar() {
    if (!_formKey.currentState!.validate()) return;

    final monto = parseMontoTarifa(_montoCtrl.text);
    if (monto == null || monto < 0) return;

    setState(() => _guardando = true);
    Navigator.of(context).pop(
      _TarifaFormResultado(
        tipo: _tipoCtrl.text.trim(),
        monto: monto,
        descripcion: _descCtrl.text.trim(),
        distancia: _distancia,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final ancho = size.width >= 600;

    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: ancho ? 80 : 16,
        vertical: 24,
      ),
      child: ConstrainedBox(
        key: const Key('tarifa-form-constrained'),
        constraints: BoxConstraints(
          maxWidth: ancho ? 520 : double.infinity,
          maxHeight: size.height * 0.9,
        ),
        child: SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.all(ancho ? 28 : 20),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Título
                  Row(
                    children: [
                      Icon(
                        _esEdicion ? Icons.edit : Icons.add_circle_outline,
                        color: Colors.indigo,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        _esEdicion ? 'Editar tarifa' : 'Nueva tarifa',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Tipo
                  _buildTipoField(),
                  const SizedBox(height: 14),

                  // Monto
                  TextFormField(
                    key: const Key('tarifa-monto'),
                    controller: _montoCtrl,
                    autofocus: _esEdicion,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Monto (Bs.)',
                      hintText: '2.00',
                      prefixText: 'Bs. ',
                      border: OutlineInputBorder(),
                    ),
                    validator: validarMontoTarifa,
                  ),
                  const SizedBox(height: 14),

                  // Tarifa por distancia
                  TarifaDistanciaCampos(
                    initial: _distancia,
                    onChanged: (config) => setState(() => _distancia = config),
                  ),
                  const SizedBox(height: 8),

                  // Descripción
                  TextFormField(
                    key: const Key('tarifa-descripcion'),
                    controller: _descCtrl,
                    maxLength: 200,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Descripción (opcional)',
                      hintText: 'Ej. Tarifa estándar para clientes',
                      border: OutlineInputBorder(),
                      alignLabelWithHint: true,
                    ),
                    validator: validarDescripcionTarifa,
                  ),

                  const SizedBox(height: 8),

                  // Botones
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
                      FilledButton.icon(
                        key: const Key('tarifa-guardar'),
                        onPressed: _guardando ? null : _guardar,
                        icon: _guardando
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Icon(_esEdicion ? Icons.save : Icons.add),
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

  /// Campo de tipo con autocompletado de sugerencias predefinidas.
  Widget _buildTipoField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          key: const Key('tarifa-tipo'),
          controller: _tipoCtrl,
          autofocus: !_esEdicion,
          textInputAction: TextInputAction.next,
          maxLength: 50,
          decoration: const InputDecoration(
            labelText: 'Tipo de tarifa',
            hintText: 'normal, estudiante, tercera_edad...',
            border: OutlineInputBorder(),
          ),
          validator: validarTipoTarifa,
        ),
        const SizedBox(height: 6),
        // Chips de sugerencia
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: _tiposSugeridos.map((sugerencia) {
            final seleccionado =
                _tipoCtrl.text.trim().toLowerCase() == sugerencia.toLowerCase();
            return ActionChip(
              label: Text(sugerencia, style: const TextStyle(fontSize: 11)),
              avatar: seleccionado ? const Icon(Icons.check, size: 14) : null,
              onPressed: () => setState(() => _tipoCtrl.text = sugerencia),
              backgroundColor: seleccionado
                  ? Colors.indigo.withValues(alpha: 0.15)
                  : null,
            );
          }).toList(),
        ),
      ],
    );
  }
}
