import 'package:flutter/material.dart';

import '../auth/auth_service.dart';

typedef CargarLineasCambioRol = Future<List<Map<String, dynamic>>> Function();

const List<AppRole> rolesAsignablesPorAdmin = <AppRole>[
  AppRole.cliente,
  AppRole.chofer,
  AppRole.control,
];

AppRole? valorInicialRolParaCambio(AppRole currentRole) =>
    rolesAsignablesPorAdmin.contains(currentRole) ? currentRole : null;

String roleLabel(AppRole role) => switch (role) {
  AppRole.cliente => 'Cliente',
  AppRole.chofer => 'Chofer',
  AppRole.control => 'Control',
  AppRole.admin => 'Administrador',
};

bool rolRequiereLinea(AppRole role) =>
    role == AppRole.chofer || role == AppRole.control;

int? idLineaParaRol(AppRole role, int? idLinea) =>
    rolRequiereLinea(role) ? idLinea : null;

const String _mensajeErrorCambioRolGenerico =
    'No se pudo cambiar el rol. Revisa los datos e inténtalo otra vez.';

const Map<String, String> _mensajesErrorCambioRolPermitidos = {
  'El rol es obligatorio': 'Selecciona un rol.',
  'No se puede asignar el rol administrador':
      'No se puede asignar el rol administrador.',
  'El rol transportista no está soportado; use chofer':
      'Use el rol Chofer en lugar de Transportista.',
  'Un administrador no puede cambiar su propio rol':
      'Un administrador no puede cambiar su propio rol.',
  'Usuario no encontrado': 'No se encontró el usuario seleccionado.',
  'Solo un administrador puede cambiar roles':
      'No tienes permisos para cambiar roles.',
  'No se puede modificar un perfil administrador':
      'No se puede modificar un perfil administrador.',
};

String mensajeErrorCambioRol(Object error) {
  final texto = switch (error) {
    StateError() => error.message,
    _ => error.toString(),
  };
  final mensaje = texto.replaceFirst('Bad state: ', '').trim();
  if (_mensajesErrorCambioRolPermitidos.containsKey(mensaje)) {
    return _mensajesErrorCambioRolPermitidos[mensaje]!;
  }
  if (mensaje.contains('no está activa')) return mensaje;
  if (mensaje.contains('requiere una línea')) {
    return 'Debe seleccionar una línea activa para chofer o control.';
  }
  if (mensaje.contains('no requiere línea')) {
    return 'Ese rol no usa línea. Selecciona Cliente.';
  }
  if (mensaje.contains('23505') || mensaje.contains('duplicate key')) {
    return 'El cambio de rol entró en conflicto con otro registro.';
  }
  return _mensajeErrorCambioRolGenerico;
}

int? idLineaDeFila(Map<String, dynamic> fila) {
  final valor = fila['id_linea'];
  if (valor is int) return valor;
  if (valor is num) return valor.toInt();
  if (valor is String) return int.tryParse(valor);
  return null;
}

String nombreLineaDeFila(Map<String, dynamic> fila) {
  final nombre = fila['nombre_linea'] as String?;
  if (nombre != null && nombre.trim().isNotEmpty) return nombre;
  final id = idLineaDeFila(fila);
  return id == null ? 'Línea' : 'Línea $id';
}

class CambioRolResultado {
  const CambioRolResultado({
    required this.rol,
    required this.idLinea,
    this.nombreLinea,
  });

  final AppRole rol;
  final int? idLinea;
  final String? nombreLinea;
}

({String id, AppRole rol, int? idLinea})? paramsCambioRol({
  required String id,
  required AppRole currentRole,
  required CambioRolResultado resultado,
}) {
  if (resultado.rol == currentRole && resultado.idLinea == null) return null;
  return (
    id: id,
    rol: resultado.rol,
    idLinea: idLineaParaRol(resultado.rol, resultado.idLinea),
  );
}

class CambiarRolDropdown extends StatelessWidget {
  const CambiarRolDropdown({
    super.key,
    required this.currentRole,
    required this.onChanged,
    this.value,
  });

  final AppRole currentRole;
  final ValueChanged<AppRole?> onChanged;
  final AppRole? value;

  @override
  Widget build(BuildContext context) {
    return DropdownButton<AppRole>(
      value: value ?? valorInicialRolParaCambio(currentRole),
      hint: const Text('Seleccionar rol'),
      isExpanded: true,
      items: [
        for (final role in rolesAsignablesPorAdmin)
          DropdownMenuItem(value: role, child: Text(roleLabel(role))),
      ],
      onChanged: onChanged,
    );
  }
}

Future<CambioRolResultado?> showCambiarRolDialog({
  required BuildContext context,
  required Map<String, dynamic> usuario,
  required AppRole currentRole,
  required CargarLineasCambioRol cargarLineas,
}) {
  return showDialog<CambioRolResultado>(
    context: context,
    builder: (_) => CambiarRolDialog(
      usuario: usuario,
      currentRole: currentRole,
      cargarLineas: cargarLineas,
    ),
  );
}

class CambiarRolDialog extends StatefulWidget {
  const CambiarRolDialog({
    super.key,
    required this.usuario,
    required this.currentRole,
    required this.cargarLineas,
  });

  final Map<String, dynamic> usuario;
  final AppRole currentRole;
  final CargarLineasCambioRol cargarLineas;

  @override
  State<CambiarRolDialog> createState() => _CambiarRolDialogState();
}

class _CambiarRolDialogState extends State<CambiarRolDialog> {
  AppRole? _rol;
  int? _idLinea;
  List<Map<String, dynamic>> _lineas = const [];
  bool _cargandoLineas = false;
  String? _errorLineas;

  @override
  void initState() {
    super.initState();
    _rol = valorInicialRolParaCambio(widget.currentRole);
    if (_rol != null && rolRequiereLinea(_rol!)) _cargarLineas();
  }

  Future<void> _cargarLineas() async {
    setState(() {
      _cargandoLineas = true;
      _errorLineas = null;
    });
    try {
      final lineas = await widget.cargarLineas();
      if (!mounted) return;
      setState(() {
        _lineas = lineas;
        _cargandoLineas = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorLineas = 'No se pudieron cargar las líneas. Intente nuevamente.';
        _cargandoLineas = false;
      });
    }
  }

  void _onRolChanged(AppRole? rol) {
    setState(() {
      _rol = rol;
      if (rol == null || !rolRequiereLinea(rol)) _idLinea = null;
    });
    if (rol != null &&
        rolRequiereLinea(rol) &&
        _lineas.isEmpty &&
        !_cargandoLineas &&
        _errorLineas == null) {
      _cargarLineas();
    }
  }

  bool get _puedeConfirmar {
    final rol = _rol;
    if (rol == null) return false;
    return !rolRequiereLinea(rol) || _idLinea != null;
  }

  String? _nombreLineaSeleccionada() {
    final id = _idLinea;
    if (id == null) return null;
    final fila = _lineas.firstWhere(
      (fila) => idLineaDeFila(fila) == id,
      orElse: () => {'id_linea': id},
    );
    return nombreLineaDeFila(fila);
  }

  void _confirmar() {
    final rol = _rol;
    if (rol == null || !_puedeConfirmar) return;
    Navigator.of(context).pop(
      CambioRolResultado(
        rol: rol,
        idLinea: idLineaParaRol(rol, _idLinea),
        nombreLinea: _nombreLineaSeleccionada(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final ancho = size.width >= 700;
    final rol = _rol;
    final requiereLinea = rol != null && rolRequiereLinea(rol);
    final lineas = _lineas
        .where((fila) => idLineaDeFila(fila) != null)
        .toList();

    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: ancho ? 40 : 16,
        vertical: 24,
      ),
      child: ConstrainedBox(
        key: const Key('cambiar-rol-constrained'),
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
                  'Cambiar rol',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                Text(
                  'Usuario: ${widget.usuario['full_name'] ?? widget.usuario['email']}',
                ),
                const SizedBox(height: 8),
                Text('Rol actual: ${roleLabel(widget.currentRole)}'),
                const SizedBox(height: 16),
                const Text('Nuevo rol:'),
                const SizedBox(height: 8),
                CambiarRolDropdown(
                  currentRole: widget.currentRole,
                  value: rol,
                  onChanged: _onRolChanged,
                ),
                if (requiereLinea) ...[
                  const SizedBox(height: 16),
                  const Text(
                    '¿A qué línea vas a formar?',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  if (_cargandoLineas)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: LinearProgressIndicator(),
                    ),
                  if (_errorLineas != null) ...[
                    Text(_errorLineas!),
                    TextButton(
                      onPressed: _cargarLineas,
                      child: const Text('Reintentar'),
                    ),
                  ],
                  if (!_cargandoLineas &&
                      _errorLineas == null &&
                      lineas.isEmpty)
                    const Text('No hay líneas activas disponibles.'),
                  if (!_cargandoLineas &&
                      _errorLineas == null &&
                      lineas.isNotEmpty)
                    DropdownButton<int>(
                      value: _idLinea,
                      hint: const Text('Seleccionar línea'),
                      isExpanded: true,
                      items: [
                        for (final fila in lineas)
                          DropdownMenuItem<int>(
                            value: idLineaDeFila(fila),
                            child: Text(nombreLineaDeFila(fila)),
                          ),
                      ],
                      onChanged: (value) => setState(() => _idLinea = value),
                    ),
                ],
                const SizedBox(height: 24),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancelar'),
                    ),
                    ElevatedButton(
                      onPressed: _puedeConfirmar ? _confirmar : null,
                      child: const Text('Confirmar'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
