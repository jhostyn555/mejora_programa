import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../auth/auth_service.dart';
import 'admin_service.dart';
import 'aviso_form_dialog.dart';
import 'cambiar_rol_dialog.dart';
import 'editar_chofer_datos.dart';
import 'editar_chofer_dialog.dart';
import 'historial_cambio_rol_list.dart';
import 'linea_dropdown_item.dart';
import 'linea_ruta_form_dialog.dart';
import 'lineas_actions.dart';
import 'parada.dart';
import 'punto_control.dart';
import 'reporte_filtro.dart';
import 'ruta_historial_screen.dart';
import 'ruta_preview.dart';
import 'usuarios_linea_dropdown.dart';
import 'usuarios_por_linea.dart';
import 'usuarios_rol_dropdown.dart';

export 'cambiar_rol_dialog.dart';

/// Opciones del menú lateral del panel administrativo.
enum AdminMenu {
  dashboard,
  lineas,
  rutasAlternas,
  usuarios,
  historiales,
  reportes,
  avisos,
  tarifas,
}

/// Panel administrativo unificado con menú lateral (NavigationDrawer).
class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  final _service = AdminService.instance;
  final _auth = AuthService();
  final _search = TextEditingController();
  final _busquedaReportesCtrl = TextEditingController();

  AdminMenu _selected = AdminMenu.dashboard;

  // Datos compartidos
  List<Map<String, dynamic>> _users = [];
  int _usersRequestId = 0;
  String? _usersError;
  List<Map<String, dynamic>> _lineas = [];
  List<Map<String, dynamic>> _lineasDropdown = [];
  Map<int, List<PuntoControlInput>> _puntosPorLinea = {};
  Map<int, bool> _visibilidadMapaPorLinea = {};
  String _filtroLineas = '';
  Map<String, int> _stats = {};
  bool _loading = false;
  int? _lineaSeleccionadaId;

  // Datos para gráficos
  List<Map<String, dynamic>> _lineasConChoferes = [];
  List<Map<String, dynamic>> _diasTransitados = [];
  List<Map<String, dynamic>> _multasPorLinea = [];

  // Filtro de línea para usuarios, historiales y reportes
  AppRole? _filtroRolUsuarios;
  int? _filtroLineaUsuarios;
  int? _filtroLineaHistorial;
  int? _filtroLineaReporte;
  String _busquedaReportes = '';

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _search.dispose();
    _busquedaReportesCtrl.dispose();
    super.dispose();
  }

  // -------------------------------------------------------------------------
  // Carga de datos
  // -------------------------------------------------------------------------

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    try {
      await Future.wait([
        _loadStats(),
        _loadUsers(),
        _loadLineas(),
        _loadLineasDropdown(),
        _loadGraficos(),
        _loadMultasPorLinea(),
      ]);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error al cargar datos: $e')));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadStats() async {
    final s = await _service.getDashboardStats();
    if (mounted) setState(() => _stats = s);
  }

  Future<void> _loadUsers() async {
    final requestId = ++_usersRequestId;
    final q = _search.text.trim().isEmpty ? null : _search.text.trim();
    final rol = _filtroRolUsuarios;
    final idLinea = _filtroLineaUsuarios;

    try {
      final list = await _service.searchUsers(
        query: q,
        rol: rol,
        idLinea: idLinea,
      );
      if (!mounted || requestId != _usersRequestId) return;
      setState(() {
        _users = list;
        _usersError = null;
      });
    } catch (_) {
      if (!mounted || requestId != _usersRequestId) return;
      setState(() => _usersError = 'No se pudieron cargar los usuarios');
    }
  }

  Future<void> _loadLineas() async {
    final results = await Future.wait<dynamic>([
      _service.getLineas(),
      _service.getPuntosControlPorLinea().catchError((_) {
        return <int, List<PuntoControlInput>>{};
      }),
      _service.getVisibilidadMapaPorLinea().catchError((_) {
        return <int, bool>{};
      }),
    ]);
    if (mounted) {
      setState(() {
        _lineas = results[0] as List<Map<String, dynamic>>;
        _puntosPorLinea = results[1] as Map<int, List<PuntoControlInput>>;
        _visibilidadMapaPorLinea = results[2] as Map<int, bool>;
      });
    }
  }

  Future<void> _loadLineasDropdown() async {
    final list = await _service.getLineasParaDropdown();
    if (mounted) setState(() => _lineasDropdown = list);
  }

  Future<void> _loadGraficos() async {
    final lineasChoferes = await _service.lineasConMasChoferes();
    final dias = _lineaSeleccionadaId != null
        ? await _service.diasMasTransitadosPorLinea(_lineaSeleccionadaId!)
        : await _service.diasMasTransitados();
    if (mounted) {
      setState(() {
        _lineasConChoferes = lineasChoferes;
        _diasTransitados = dias;
      });
    }
  }

  Future<void> _loadMultasPorLinea() async {
    final multas = await _service.multasPorLinea();
    if (mounted) setState(() => _multasPorLinea = multas);
  }

  // -------------------------------------------------------------------------
  // Helpers de rol
  // -------------------------------------------------------------------------

  Color _roleColor(AppRole r) => switch (r) {
    AppRole.admin => Colors.red,
    AppRole.control => Colors.orange,
    AppRole.chofer => Colors.blue,
    AppRole.cliente => Colors.green,
  };

  Future<void> _cambiarRol(Map<String, dynamic> u) async {
    final currentRole = roleFromString(u['role'] as String?);

    final resultado = await showCambiarRolDialog(
      context: context,
      usuario: u,
      currentRole: currentRole,
      cargarLineas: () => _service.getLineasParaDropdown(soloActivas: true),
    );
    if (resultado == null || !mounted) return;

    final params = paramsCambioRol(
      id: u['id'] as String,
      currentRole: currentRole,
      resultado: resultado,
    );
    if (params == null) return;

    try {
      await _service.setUserRoleWithLine(params.id, params.rol, params.idLinea);
      if (!mounted) return;

      final idLinea = params.idLinea;
      final destino = resultado.nombreLinea ?? 'la línea $idLinea';
      final mensaje = idLinea == null
          ? 'Rol cambiado a ${roleLabel(params.rol)}'
          : 'Rol cambiado a ${roleLabel(params.rol)} en $destino';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(mensaje)));
      _loadUsers();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No se pudo cambiar el rol. Revisa los datos e inténtalo otra vez.',
          ),
        ),
      );
    }
  }

  Future<void> _editarDatosChofer(Map<String, dynamic> u) async {
    final userId = u['id'] as String;
    final nombre = (u['full_name'] as String?)?.trim().isNotEmpty == true
        ? u['full_name'] as String
        : (u['email'] as String?) ?? '';

    try {
      final guardado = await showEditarChoferDialog(
        context: context,
        nombreUsuario: nombre,
        cargarDatos: () => _service.loadDatosChofer(userId),
        guardarDatos: (datos) => _service.saveDatosChofer(userId, datos),
        cargarVisibilidadMapa: (idLinea) async =>
            _visibilidadMapaPorLinea[idLinea] ?? false,
        guardarVisibilidadMapa: (idLinea, visible) =>
            _service.setVisibilidadMapa(idLinea, visible),
      );
      if (guardado == true && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Datos de chofer guardados')),
        );
        _loadUsers();
        _loadLineas();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(mensajeErrorEditarChofer(e))));
    }
  }

  void _volverPanelUsuario(BuildContext drawerContext) {
    final scaffold = Scaffold.of(drawerContext);
    if (scaffold.isDrawerOpen) scaffold.closeDrawer();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _cerrarSesion() async {
    await _auth.signOut();
    if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  // -------------------------------------------------------------------------
  // Utilidades de responsividad
  // -------------------------------------------------------------------------

  bool _esPantallaPequena(BuildContext context) {
    return MediaQuery.of(context).size.width < 600;
  }

  // =========================================================================
  // Pantallas del menú
  // =========================================================================

  // -------------------------------------------------------------------------
  // Dashboard
  // -------------------------------------------------------------------------

  Widget _dashboardScreen(BuildContext context) {
    final esMovil = _esPantallaPequena(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Dashboard',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'Resumen general del sistema de transporte',
            style: TextStyle(color: Colors.grey, fontSize: 16),
          ),
          const SizedBox(height: 24),

          // Tarjetas de estadísticas
          _estadisticasRow(esMovil),

          const SizedBox(height: 24),

          // Selector de línea para filtrar gráfico de días transitados
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.grey[900],
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey[700]!),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                value: _lineaSeleccionadaId,
                hint: const Text(
                  'Seleccionar línea para ver días transitados',
                  style: TextStyle(color: Colors.grey, fontSize: 14),
                ),
                items: [
                  const DropdownMenuItem<int>(
                    value: null,
                    child: Text(
                      'Todas las líneas',
                      style: TextStyle(fontSize: 14),
                    ),
                  ),
                  ..._lineasDropdown.map(
                    (l) => DropdownMenuItem<int>(
                      value: l['id_linea'] as int,
                      child: Text(
                        l['nombre_linea'] as String,
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                  ),
                ],
                onChanged: (val) => setState(() {
                  _lineaSeleccionadaId = val;
                  _loadGraficos();
                }),
                dropdownColor: Colors.grey[850],
                style: const TextStyle(color: Colors.white, fontSize: 14),
                icon: const Icon(Icons.arrow_drop_down, color: Colors.grey),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Gráficos
          Row(
            children: [
              Expanded(child: _graficoTortaLineas()),
              if (!esMovil) const SizedBox(width: 16),
              if (!esMovil) Expanded(child: _graficoLineaDias()),
            ],
          ),

          // Resumen de Multas por Líneas (5 más recientes)
          const SizedBox(height: 24),
          const Text(
            'Multas por Líneas',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          if (_multasPorLinea.isEmpty)
            const Center(child: Text('No hay multas registradas recientemente'))
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Últimas 5 multas registradas',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ..._multasPorLinea.map((m) {
                      final monto = m['monto'] as double? ?? 0;
                      final fecha = _formatoFecha(m['fecha_hora'] as String?);
                      final estado = m['estado'] as String? ?? 'pendiente';
                      final colorEstado = estado == 'pagada'
                          ? Colors.green
                          : Colors.orange;
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          child: Text(
                            (m['nombre_linea'] as String? ?? 'L').isNotEmpty
                                ? (m['nombre_linea'] as String)[0].toUpperCase()
                                : 'L',
                          ),
                        ),
                        title: Text(
                          '${m['nombre_linea'] ?? 'Línea'} • ${m['placa'] ?? 'Sin placa'}',
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Chofer: ${m['nombre_chofer'] ?? 'Sin asignar'}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            Text(
                              '$fecha  •  Bs. ${monto.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: colorEstado.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            estado.toUpperCase(),
                            style: TextStyle(
                              color: colorEstado,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),

          // Acciones rápidas
          const SizedBox(height: 24),
          const Text(
            'Acciones rápidas',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          if (!esMovil)
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _quickActionWeb(
                  'Gestionar Líneas',
                  Icons.route,
                  Colors.blue,
                  () => setState(() => _selected = AdminMenu.lineas),
                ),
                _quickActionWeb(
                  'Gestionar Usuarios',
                  Icons.people,
                  Colors.green,
                  () => setState(() => _selected = AdminMenu.usuarios),
                ),
                _quickActionWeb(
                  'Publicar Aviso',
                  Icons.announcement,
                  Colors.orange,
                  () => setState(() => _selected = AdminMenu.avisos),
                ),
                _quickActionWeb(
                  'Editar Tarifas',
                  Icons.attach_money,
                  Colors.purple,
                  () => setState(() => _selected = AdminMenu.tarifas),
                ),
              ],
            ),
          if (esMovil)
            SizedBox(
              height: 56,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _quickActionMovil(
                    'Líneas',
                    Icons.route,
                    Colors.blue,
                    () => setState(() => _selected = AdminMenu.lineas),
                  ),
                  const SizedBox(width: 10),
                  _quickActionMovil(
                    'Usuarios',
                    Icons.people,
                    Colors.green,
                    () => setState(() => _selected = AdminMenu.usuarios),
                  ),
                  const SizedBox(width: 10),
                  _quickActionMovil(
                    'Aviso',
                    Icons.announcement,
                    Colors.orange,
                    () => setState(() => _selected = AdminMenu.avisos),
                  ),
                  const SizedBox(width: 10),
                  _quickActionMovil(
                    'Tarifas',
                    Icons.attach_money,
                    Colors.purple,
                    () => setState(() => _selected = AdminMenu.tarifas),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Tarjetas de estadísticas (responsivo)
  // -------------------------------------------------------------------------

  Widget _estadisticasRow(bool esMovil) {
    final stats = [
      _statCard('Líneas', '${_stats['lineas'] ?? 0}', Icons.route, Colors.blue),
      _statCard(
        'Choferes',
        '${_stats['choferes'] ?? 0}',
        Icons.person,
        Colors.green,
      ),
      _statCard(
        'Control',
        '${_stats['controles'] ?? 0}',
        Icons.security,
        Colors.orange,
      ),
      _statCard(
        'Vehículos',
        '${_stats['vehiculos'] ?? 0}',
        Icons.directions_bus,
        Colors.purple,
      ),
    ];

    if (esMovil) {
      return GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1.4,
        children: stats,
      );
    } else {
      return Row(
        children: stats
            .map(
              (s) => Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: s,
                ),
              ),
            )
            .toList(),
      );
    }
  }

  Widget _statCard(String titulo, String valor, IconData icono, Color color) {
    final esMovil = _esPantallaPequena(context);

    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icono, size: esMovil ? 32 : 36, color: color),
            const SizedBox(height: 8),
            Text(
              valor,
              style: TextStyle(
                fontSize: esMovil ? 24 : 32,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              titulo,
              style: TextStyle(
                fontSize: esMovil ? 12 : 14,
                color: Colors.grey[700],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Gráfico de torta — Líneas con más choferes
  // -------------------------------------------------------------------------

  Widget _graficoTortaLineas() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Líneas con más Choferes',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            if (_lineasConChoferes.isEmpty)
              const Center(child: Text('No hay datos disponibles'))
            else
              SizedBox(
                height: 280,
                child: PieChart(
                  PieChartData(
                    sections: _lineasConChoferes.map((l) {
                      final cantidad = l['cantidad_choferes'] as int;
                      return PieChartSectionData(
                        value: cantidad.toDouble(),
                        title: '$cantidad',
                        radius: 60,
                        titleStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                        color: _colorParaSeccion(_lineasConChoferes.indexOf(l)),
                      );
                    }).toList(),
                    centerSpaceRadius: 40,
                    sectionsSpace: 2,
                  ),
                ),
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: _lineasConChoferes.map((l) {
                final idx = _lineasConChoferes.indexOf(l);
                final cantidad = l['cantidad_choferes'] as int;
                final nombre = l['nombre_linea'] as String;
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: _colorParaSeccion(idx),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '$nombre: $cantidad',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Color _colorParaSeccion(int idx) {
    const colores = [
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.red,
      Colors.purple,
    ];
    return colores[idx % colores.length];
  }

  // -------------------------------------------------------------------------
  // Gráfico de línea — Días más transitados
  // -------------------------------------------------------------------------

  Widget _graficoLineaDias() {
    final lineaSeleccionada = _lineasDropdown.firstWhere(
      (l) => l['id_linea'] == _lineaSeleccionadaId,
      orElse: () => <String, dynamic>{'nombre_linea': ''},
    );
    final nombreLinea = lineaSeleccionada['nombre_linea'] as String? ?? '';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              nombreLinea.isNotEmpty
                  ? 'Días más Transitados - $nombreLinea'
                  : 'Días más Transitados (Todas las líneas)',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            if (_diasTransitados.isEmpty)
              const Center(child: Text('No hay datos disponibles'))
            else
              SizedBox(
                height: 280,
                child: LineChart(
                  LineChartData(
                    gridData: FlGridData(show: true),
                    titlesData: FlTitlesData(
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 28,
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          getTitlesWidget: (value, meta) {
                            final idx = value.toInt();
                            if (idx >= 0 && idx < _diasTransitados.length) {
                              final fecha =
                                  _diasTransitados[idx]['fecha'] as String;
                              final partes = fecha.split('-');
                              return Text(
                                '${partes[2]}/${partes[1]}',
                                style: const TextStyle(fontSize: 10),
                              );
                            }
                            return const Text('');
                          },
                          reservedSize: 28,
                        ),
                      ),
                    ),
                    borderData: FlBorderData(show: true),
                    lineBarsData: [
                      LineChartBarData(
                        spots: _diasTransitados.asMap().entries.map((e) {
                          return FlSpot(
                            e.key.toDouble(),
                            (e.value['viajes'] as int).toDouble(),
                          );
                        }).toList(),
                        isCurved: true,
                        color: Colors.blue,
                        barWidth: 3,
                        dotData: FlDotData(show: true),
                        belowBarData: BarAreaData(
                          show: true,
                          color: Colors.blue.withValues(alpha: 0.2),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Líneas (CRUD)
  // -------------------------------------------------------------------------

  Widget _lineasScreen() {
    final termino = _filtroLineas.trim().toLowerCase();
    final lineasVisibles = termino.isEmpty
        ? _lineas
        : _lineas.where((l) {
            final nombre = (l['nombre_linea'] as String? ?? '').toLowerCase();
            final origen = (l['origen_nombre'] as String? ?? '').toLowerCase();
            final destino = (l['destino_nombre'] as String? ?? '')
                .toLowerCase();
            return nombre.contains(termino) ||
                origen.contains(termino) ||
                destino.contains(termino);
          }).toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                    labelText: 'Buscar línea por nombre',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (value) => setState(() => _filtroLineas = value),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${lineasVisibles.length} de ${_lineas.length}',
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
              const SizedBox(width: 12),
              LineasActions(
                onCrear: _crearLineaDialog,
                onCrearRutaAlterna: _crearRutaAlternaDialog,
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : lineasVisibles.isEmpty
              ? Center(
                  child: Text(
                    _lineas.isEmpty
                        ? 'No hay líneas registradas'
                        : 'No se encontraron líneas con "$_filtroLineas"',
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: lineasVisibles.length,
                  itemBuilder: (context, i) {
                    final l = lineasVisibles[i];
                    final id = l['id_linea'] as int;
                    final nombre = l['nombre_linea'] as String? ?? '';
                    final descripcion = l['descripcion'] as String? ?? '';
                    final activo = l['activo'] == true;
                    final visibleMapa = _visibilidadMapaPorLinea[id] ?? false;
                    final origen = l['origen_nombre'] as String? ?? '';
                    final destino = l['destino_nombre'] as String? ?? '';
                    final ubicacion = (origen.isNotEmpty || destino.isNotEmpty)
                        ? '\n${origen.isEmpty ? '?' : origen} → ${destino.isEmpty ? '?' : destino}'
                        : '';
                    final cantidadPuntos = _puntosPorLinea[id]?.length ?? 0;
                    final puntosTexto = cantidadPuntos == 0
                        ? ''
                        : '\n$cantidadPuntos punto(s) de control';
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        leading: CircleAvatar(
                          child: Text(
                            nombre.isNotEmpty ? nombre[0].toUpperCase() : '?',
                          ),
                        ),
                        title: Text(nombre),
                        subtitle: Text(
                          '${descripcion.isNotEmpty ? descripcion : 'Sin descripción'}$ubicacion$puntosTexto',
                        ),
                        isThreeLine:
                            ubicacion.isNotEmpty || puntosTexto.isNotEmpty,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Switch(
                              value: activo,
                              onChanged: (val) async {
                                await _service.updateLinea(id, activo: val);
                                _loadLineas();
                              },
                            ),
                            Tooltip(
                              message: 'Mostrar en el mapa del cliente',
                              child: Switch(
                                value: visibleMapa,
                                onChanged: (val) async {
                                  await _service.setVisibilidadMapa(id, val);
                                  _loadLineas();
                                },
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.edit, color: Colors.blue),
                              tooltip: 'Editar',
                              onPressed: () => _editarLinea(id, l),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              tooltip: 'Eliminar',
                              onPressed: () => _eliminarLinea(id),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _crearRutaAlternaDialog() async {
    List<LineaDropdownItem> lineas;
    try {
      lineas = await _service.getLineasConUbicacionParaSelector();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudieron cargar las líneas: $e')),
        );
      }
      return;
    }
    if (!mounted) return;
    if (lineas.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No hay líneas registradas para crear una alterna'),
        ),
      );
      return;
    }

    final data = await LineaRutaFormDialog.show(
      context: context,
      title: 'Nueva ruta alterna',
      crearRuta: true,
      rutaAlterna: true,
      lineasParaAlterna: lineas,
    );
    if (data == null) return;

    final preview = data['ruta'] as RutaPreview?;
    if (preview == null) return;
    try {
      await _service.createRutaAlterna(
        idLinea: data['id_linea'] as int,
        ruta: preview,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ruta alterna creada correctamente')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo crear la ruta alterna. Intenta de nuevo.'),
        ),
      );
    }
  }

  Future<void> _crearLineaDialog() async {
    final data = await LineaRutaFormDialog.show(
      context: context,
      title: 'Nueva línea',
      crearRuta: true,
    );
    if (data == null) return;

    try {
      await _service.createLineaConRuta(
        nombre: data['nombre'] as String,
        descripcion: (data['descripcion'] as String).isEmpty
            ? null
            : data['descripcion'] as String,
        origenNombre: data['origen_nombre'] as String?,
        destinoNombre: data['destino_nombre'] as String?,
        latitudOrigen: data['latitud_origen'] as double?,
        longitudOrigen: data['longitud_origen'] as double?,
        latitudDestino: data['latitud_destino'] as double?,
        longitudDestino: data['longitud_destino'] as double?,
        puntosControl: data['puntos_control'] as List<PuntoControlInput>,
        paradas: data['paradas'] as List<ParadaInput>,
        ruta: data['ruta'] as RutaPreview,
      );
      _loadLineas();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo crear la línea y la ruta: $e')),
      );
    }
  }

  Future<void> _editarLinea(int id, Map<String, dynamic> linea) async {
    List<PuntoControlInput> puntosIniciales;
    List<ParadaInput> paradasIniciales;
    try {
      puntosIniciales = await _service.getPuntosControl(id);
      paradasIniciales = await _service.getParadas(id);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'No se pudieron cargar puntos de control y paradas: $e',
            ),
          ),
        );
      }
      return;
    }
    if (!mounted) return;

    final data = await LineaRutaFormDialog.show(
      context: context,
      title: 'Editar línea',
      nombre: linea['nombre_linea'] as String? ?? '',
      descripcion: linea['descripcion'] as String? ?? '',
      origenNombre: linea['origen_nombre'] as String? ?? '',
      destinoNombre: linea['destino_nombre'] as String? ?? '',
      latitudOrigen: numeroTexto(linea['latitud_origen']),
      longitudOrigen: numeroTexto(linea['longitud_origen']),
      latitudDestino: numeroTexto(linea['latitud_destino']),
      longitudDestino: numeroTexto(linea['longitud_destino']),
      puntosControlIniciales: puntosIniciales,
      paradasIniciales: paradasIniciales,
    );
    if (data == null) return;

    try {
      await _service.updateLinea(
        id,
        nombre: data['nombre'] as String?,
        descripcion: data['descripcion'] as String?,
        origenNombre: data['origen_nombre'] as String?,
        destinoNombre: data['destino_nombre'] as String?,
        latitudOrigen: data['latitud_origen'] as double?,
        longitudOrigen: data['longitud_origen'] as double?,
        latitudDestino: data['latitud_destino'] as double?,
        longitudDestino: data['longitud_destino'] as double?,
        puntosControl: data['puntos_control'] as List<PuntoControlInput>,
        paradas: data['paradas'] as List<ParadaInput>,
      );
      _loadLineas();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo actualizar la línea: $e')),
      );
    }
  }

  Future<void> _eliminarLinea(int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar línea'),
        content: const Text('¿Está seguro de eliminar esta línea?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      await _service.deleteLinea(id);
      _loadLineas();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Línea eliminada')));
      }
    }
  }

  // -------------------------------------------------------------------------
  // Usuarios
  // -------------------------------------------------------------------------

  Widget _usuariosScreen() {
    final nombresLineas = <int, String>{};
    for (final linea in _lineasDropdown) {
      final idLinea = idLineaDeFila(linea);
      if (idLinea != null) {
        nombresLineas[idLinea] = nombreLineaDeFila(linea);
      }
    }
    final descripcionFiltros = descripcionFiltrosUsuarios(
      rol: _filtroRolUsuarios,
      idLinea: _filtroLineaUsuarios,
      nombresLineas: nombresLineas,
    );
    final hayFiltrosUsuarios =
        _filtroRolUsuarios != null ||
        _filtroLineaUsuarios != null ||
        _search.text.trim().isNotEmpty;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _search,
                onSubmitted: (_) {
                  setState(() => _usersError = null);
                  _loadUsers();
                },
                decoration: const InputDecoration(
                  labelText: 'Buscar por nombre, correo o rol',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  UsuariosRolDropdown(
                    value: _filtroRolUsuarios,
                    onChanged: (valor) {
                      setState(() {
                        _filtroRolUsuarios = valor;
                        _usersError = null;
                      });
                      _loadUsers();
                    },
                  ),
                  UsuariosLineaDropdown(
                    value: _filtroLineaUsuarios,
                    lineas: _lineasDropdown,
                    onChanged: (valor) {
                      setState(() {
                        _filtroLineaUsuarios = valor;
                        _usersError = null;
                      });
                      _loadUsers();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                descripcionFiltros,
                style: TextStyle(color: Colors.grey[400], fontSize: 12),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _usersError != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline, color: Colors.orange),
                      const SizedBox(height: 8),
                      Text(_usersError!),
                      const SizedBox(height: 8),
                      ElevatedButton(
                        onPressed: _loadUsers,
                        child: const Text('Reintentar'),
                      ),
                    ],
                  ),
                )
              : _users.isEmpty
              ? Center(
                  child: Text(
                    mensajeSinUsuarios(hayFiltros: hayFiltrosUsuarios),
                  ),
                )
              : ListView.builder(
                  itemCount: _users.length,
                  itemBuilder: (context, i) {
                    final u = _users[i];
                    final role = roleFromString(u['role'] as String?);
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: _roleColor(
                          role,
                        ).withValues(alpha: 0.2),
                        child: Icon(Icons.person, color: _roleColor(role)),
                      ),
                      title: Text(
                        (u['full_name'] as String).isNotEmpty
                            ? u['full_name'] as String
                            : u['email'] as String,
                      ),
                      subtitle: Text(
                        subtituloUsuarioConLinea(u),
                        style: TextStyle(
                          color: _roleColor(role),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (role == AppRole.chofer)
                            IconButton(
                              tooltip: 'Editar datos de chofer',
                              icon: const Icon(
                                Icons.directions_bus,
                                color: Colors.green,
                              ),
                              onPressed: () => _editarDatosChofer(u),
                            ),
                          IconButton(
                            tooltip: 'Cambiar rol',
                            icon: const Icon(Icons.edit, color: Colors.blue),
                            onPressed: () => _cambiarRol(u),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // Historiales de línea
  // -------------------------------------------------------------------------

  Widget _historialesScreen() {
    return Column(
      children: [
        // Dropdown para filtrar por línea
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.grey[900],
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey[700]!),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                value: _filtroLineaHistorial,
                hint: const Text(
                  'Seleccionar línea para filtrar historiales',
                  style: TextStyle(color: Colors.grey, fontSize: 14),
                ),
                items: [
                  const DropdownMenuItem<int>(
                    value: null,
                    child: Text(
                      'Todas las líneas',
                      style: TextStyle(fontSize: 14),
                    ),
                  ),
                  ..._lineasDropdown.map(
                    (l) => DropdownMenuItem<int>(
                      value: l['id_linea'] as int,
                      child: Text(
                        l['nombre_linea'] as String,
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                  ),
                ],
                onChanged: (val) => setState(() => _filtroLineaHistorial = val),
                dropdownColor: Colors.grey[850],
                style: const TextStyle(color: Colors.white, fontSize: 14),
                icon: const Icon(Icons.arrow_drop_down, color: Colors.grey),
              ),
            ),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: Column(
            children: [
              Expanded(
                flex: 3,
                child: FutureBuilder<List<Map<String, dynamic>>>(
                  future: _filtroLineaHistorial != null
                      ? _service.getHistorialesPorLinea(_filtroLineaHistorial!)
                      : _service.getHistoriales(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return Center(child: Text('Error: ${snapshot.error}'));
                    }
                    final historiales = snapshot.data ?? [];
                    if (historiales.isEmpty) {
                      return Center(
                        child: Text(
                          _filtroLineaHistorial != null
                              ? 'No hay historiales para esta línea'
                              : 'No hay historiales de viajes registrados',
                        ),
                      );
                    }
                    return ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: historiales.length,
                      itemBuilder: (context, i) {
                        final h = historiales[i];
                        final placa = h['placa'] ?? 'N/A';
                        final lineaNombre = h['linea_nombre'] ?? 'N/A';
                        final transportista =
                            h['transportista'] ?? 'Sin asignar';
                        final rutaNombre = h['ruta_nombre'] ?? 'N/A';
                        final inicio = h['fecha_inicio'] as String?;
                        final fin = h['fecha_fin'] as String?;
                        final pasajeros = h['cantidad_pasajeros'] as int?;
                        final descripcion = h['descripcion_cambio'] as String?;

                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: ListTile(
                            leading: const Icon(
                              Icons.directions_bus,
                              color: Colors.blue,
                            ),
                            title: Text('$lineaNombre • $placa'),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Transportista: $transportista'),
                                Text('Ruta: $rutaNombre'),
                                Text('Inicio: ${_formatoFecha(inicio)}'),
                                if (fin != null)
                                  Text('Fin: ${_formatoFecha(fin)}'),
                                if (pasajeros != null)
                                  Text('Pasajeros: $pasajeros'),
                                if (descripcion != null &&
                                    descripcion.isNotEmpty)
                                  Text(descripcion),
                              ],
                            ),
                            trailing: const Icon(Icons.chevron_right),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 220,
                child: SingleChildScrollView(
                  child: HistorialCambioRolList(
                    cambios: _service.getCambiosRol(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _formatoFecha(String? iso) {
    if (iso == null) return '—';
    try {
      final dt = DateTime.parse(iso).toLocal();
      return '${dt.day}/${dt.month}/${dt.year} ${dt.hour}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return iso;
    }
  }

  // -------------------------------------------------------------------------
  // Reportes
  // -------------------------------------------------------------------------

  Widget _reportesScreen() {
    return Column(
      children: [
        // Búsqueda por nombre, carnet, precio de multa o línea
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
          child: TextField(
            controller: _busquedaReportesCtrl,
            onChanged: (valor) => setState(() => _busquedaReportes = valor),
            decoration: const InputDecoration(
              labelText: 'Buscar por nombre, carnet, multa o línea',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
            ),
          ),
        ),
        // Dropdown para filtrar multas por línea
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.grey[900],
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey[700]!),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                value: _filtroLineaReporte,
                hint: const Text(
                  'Seleccionar línea para filtrar',
                  style: TextStyle(color: Colors.grey, fontSize: 14),
                ),
                items: [
                  const DropdownMenuItem<int>(
                    value: null,
                    child: Text(
                      'Todas las líneas',
                      style: TextStyle(fontSize: 14),
                    ),
                  ),
                  ..._lineasDropdown.map(
                    (l) => DropdownMenuItem<int>(
                      value: l['id_linea'] as int,
                      child: Text(
                        l['nombre_linea'] as String,
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                  ),
                ],
                onChanged: (val) => setState(() => _filtroLineaReporte = val),
                dropdownColor: Colors.grey[850],
                style: const TextStyle(color: Colors.white, fontSize: 14),
                icon: const Icon(Icons.arrow_drop_down, color: Colors.grey),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Choferes
        _reporteChoferesSimple(),

        const SizedBox(height: 24),

        // Control
        _reporteControlSimple(),
      ],
    );
  }

  Widget _reporteChoferesSimple() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _service.reporteChoferes(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }
        if (snapshot.hasError) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Error: ${snapshot.error}'),
            ),
          );
        }
        final data = filtrarReportes(
          snapshot.data ?? [],
          consulta: _busquedaReportes,
          idLinea: _filtroLineaReporte,
        );
        if (data.isEmpty) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('No hay datos de choferes')),
            ),
          );
        }
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Reporte de Choferes',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                ...data.map(
                  (r) => ListTile(
                    title: Text(r['nombre'] ?? 'Sin nombre'),
                    subtitle: Text(
                      'CI: ${r['ci']}  •  Línea: ${_lineaReporte(r)}  •  Viajes: ${r['total_viajes']}  •  Multas: ${r['total_multas']}  •  Bs. ${r['monto_multas']?.toStringAsFixed(2) ?? '0.00'}',
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _reporteControlSimple() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _service.reporteControl(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }
        if (snapshot.hasError) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Error: ${snapshot.error}'),
            ),
          );
        }
        final data = filtrarReportes(
          snapshot.data ?? [],
          consulta: _busquedaReportes,
          idLinea: _filtroLineaReporte,
        );
        if (data.isEmpty) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('No hay datos de control')),
            ),
          );
        }
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Reporte de Control',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                ...data.map(
                  (r) => ListTile(
                    title: Text(r['nombre'] ?? 'Sin nombre'),
                    subtitle: Text(
                      'CI: ${r['ci']}  •  Línea: ${_lineaReporte(r)}  •  Multas: ${r['total_multas']}  •  Avisos: ${r['total_avisos']}  •  Bs. ${r['monto_multas']?.toStringAsFixed(2) ?? '0.00'}',
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _lineaReporte(Map<String, dynamic> fila) {
    final lineas = (fila['lineas'] as String?)?.trim() ?? '';
    return lineas.isEmpty ? 'Sin línea' : lineas;
  }

  // -------------------------------------------------------------------------
  // Avisos
  // -------------------------------------------------------------------------

  Widget _avisosScreen() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Publica avisos con título y mensaje para mantener informados '
                  'a choferes y clientes.',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                icon: const Icon(Icons.announcement),
                label: const Text('Publicar Aviso'),
                onPressed: _publicarAviso,
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _service.getAvisos(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(child: Text('Error: ${snapshot.error}'));
              }
              final avisos = snapshot.data ?? [];
              if (avisos.isEmpty) {
                return const Center(child: Text('No hay avisos publicados'));
              }
              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: avisos.length,
                itemBuilder: (context, i) {
                  final a = avisos[i];
                  final titulo = (a['titulo'] as String?)?.trim() ?? '';
                  final mensaje = a['mensaje'] as String? ?? '';
                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      leading: const Icon(
                        Icons.announcement,
                        color: Colors.orange,
                      ),
                      title: Text(
                        titulo.isNotEmpty ? titulo : mensaje,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (titulo.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(mensaje),
                            ),
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              'Publicado: ${_formatoFecha(a['fecha_hora'] as String?)}',
                              style: TextStyle(color: Colors.grey[500]),
                            ),
                          ),
                        ],
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        tooltip: 'Eliminar aviso',
                        onPressed: () => _eliminarAviso(a['id_aviso'] as int),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _publicarAviso() async {
    final resultado = await showAvisoFormDialog(context: context);
    if (resultado == null || !mounted) return;

    try {
      await _service.crearAviso(
        titulo: resultado.titulo,
        mensaje: resultado.mensaje,
      );
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aviso publicado correctamente')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo publicar el aviso: $e')),
      );
    }
  }

  Future<void> _eliminarAviso(int idAviso) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar aviso'),
        content: const Text('¿Está seguro de eliminar este aviso?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      await _service.eliminarAviso(idAviso);
    }
  }

  // -------------------------------------------------------------------------
  // Tarifas
  // -------------------------------------------------------------------------

  Widget _tarifasScreen() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _service.getTarifas(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Text(
              'Error: ${snapshot.error}\n\nNota: ejecute supabase/create_tarifa_table.sql en el SQL Editor de Supabase para crear la tabla de tarifas.',
            ),
          );
        }
        final tarifas = snapshot.data ?? [];
        if (tarifas.isEmpty) {
          return const Center(child: Text('No hay tarifas registradas'));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: tarifas.length,
          itemBuilder: (context, i) {
            final t = tarifas[i];
            final id = t['id_tarifa'] as int;
            final tipo = t['tipo'] as String? ?? '';
            final monto = (t['monto'] as num? ?? 0).toDouble();
            final descripcion = t['descripcion'] as String? ?? '';
            final activo = t['activo'] == true;
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                leading: CircleAvatar(
                  child: Text(tipo.isNotEmpty ? tipo[0].toUpperCase() : '?'),
                ),
                title: Text(tipo),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Bs. ${monto.toStringAsFixed(2)}'),
                    if (descripcion.isNotEmpty)
                      Text(
                        descripcion,
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                  ],
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(
                      value: activo,
                      onChanged: (val) => _actualizarTarifa(
                        id,
                        tipo: tipo,
                        monto: monto,
                        descripcion: descripcion,
                        activo: val,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit, color: Colors.blue),
                      tooltip: 'Editar monto',
                      onPressed: () =>
                          _editarTarifa(id, tipo, monto, descripcion),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _editarTarifa(
    int id,
    String tipo,
    double monto,
    String descripcion,
  ) async {
    final montoCtrl = TextEditingController(text: monto.toStringAsFixed(2));
    final tipoCtrl = TextEditingController(text: tipo);
    final descCtrl = TextEditingController(text: descripcion);
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Editar tarifa'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: tipoCtrl,
              decoration: const InputDecoration(
                labelText: 'Tipo',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: montoCtrl,
              decoration: const InputDecoration(
                labelText: 'Monto (Bs.)',
                border: OutlineInputBorder(),
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: descCtrl,
              decoration: const InputDecoration(
                labelText: 'Descripción',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () async {
              final m = double.tryParse(montoCtrl.text);
              if (m == null || m < 0) return;
              await _service.actualizarTarifa(
                idTarifa: id,
                monto: m,
                tipo: tipoCtrl.text,
                descripcion: descCtrl.text,
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  Future<void> _actualizarTarifa(
    int id, {
    required String tipo,
    required double monto,
    required String descripcion,
    required bool activo,
  }) async {
    await _service.actualizarTarifa(
      idTarifa: id,
      monto: monto,
      tipo: tipo,
      descripcion: descripcion,
      activo: activo,
    );
  }

  // =========================================================================
  // Botones de acción rápida (responsivo)
  // =========================================================================

  Widget _quickActionWeb(
    String texto,
    IconData icono,
    Color color,
    VoidCallback onTap,
  ) {
    return ActionChip(
      avatar: Icon(icono, size: 16, color: color),
      label: Text(texto, style: const TextStyle(fontSize: 12)),
      onPressed: onTap,
      backgroundColor: color.withValues(alpha: 0.1),
      labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
    );
  }

  Widget _quickActionMovil(
    String texto,
    IconData icono,
    Color color,
    VoidCallback onTap,
  ) {
    return ActionChip(
      avatar: Icon(icono, size: 16, color: color),
      label: Text(texto, style: const TextStyle(fontSize: 11)),
      onPressed: onTap,
      backgroundColor: color.withValues(alpha: 0.1),
      labelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
    );
  }

  // =========================================================================
  // Build
  // =========================================================================

  @override
  Widget build(BuildContext context) {
    final pantallas = {
      AdminMenu.dashboard: _dashboardScreen(context),
      AdminMenu.lineas: _lineasScreen(),
      AdminMenu.rutasAlternas: RutaHistorialScreen(),
      AdminMenu.usuarios: _usuariosScreen(),
      AdminMenu.historiales: _historialesScreen(),
      AdminMenu.reportes: _reportesScreen(),
      AdminMenu.avisos: _avisosScreen(),
      AdminMenu.tarifas: _tarifasScreen(),
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('Panel Administrativo'),
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu),
            tooltip: 'Menú',
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Cerrar sesión',
            onPressed: _cerrarSesion,
          ),
        ],
      ),
      drawer: NavigationDrawer(
        selectedIndex: AdminMenu.values.indexOf(_selected),
        onDestinationSelected: (i) =>
            setState(() => _selected = AdminMenu.values[i]),
        children: [
          const DrawerHeader(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.admin_panel_settings,
                  size: 48,
                  color: Colors.indigo,
                ),
                SizedBox(height: 12),
                Text(
                  'Trufi Admin',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                Text(
                  'Alcaldía de Cochabamba',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
          const Divider(thickness: 1),
          _menuItem(
            AdminMenu.dashboard,
            Icons.dashboard_outlined,
            Icons.dashboard,
            'Dashboard',
          ),
          _menuItem(
            AdminMenu.lineas,
            Icons.route_outlined,
            Icons.route,
            'Línea',
          ),
          _menuItem(
            AdminMenu.rutasAlternas,
            Icons.directions_outlined,
            Icons.directions,
            'Historial de rutas',
          ),
          _menuItem(
            AdminMenu.usuarios,
            Icons.people_outlined,
            Icons.people,
            'Usuarios',
          ),
          _menuItem(
            AdminMenu.historiales,
            Icons.history_outlined,
            Icons.history,
            'Historiales de línea',
          ),
          _menuItem(
            AdminMenu.reportes,
            Icons.bar_chart_outlined,
            Icons.bar_chart,
            'Reportes',
          ),
          _menuItem(
            AdminMenu.avisos,
            Icons.announcement_outlined,
            Icons.announcement,
            'Avisos',
          ),
          _menuItem(
            AdminMenu.tarifas,
            Icons.attach_money_outlined,
            Icons.attach_money,
            'Tarifas',
          ),
          const Divider(thickness: 1),
          Builder(
            builder: (drawerContext) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: ListTile(
                leading: const Icon(Icons.arrow_back),
                title: const Text('Volver a panel usuario'),
                onTap: () => _volverPanelUsuario(drawerContext),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text(
                'Cerrar sesión',
                style: TextStyle(color: Colors.red),
              ),
              onTap: _cerrarSesion,
            ),
          ),
        ],
      ),
      body: pantallas[_selected] ?? _dashboardScreen(context),
    );
  }

  NavigationDrawerDestination _menuItem(
    AdminMenu menu,
    IconData iconoOut,
    IconData iconoIn,
    String label,
  ) {
    return NavigationDrawerDestination(
      icon: Icon(iconoOut),
      selectedIcon: Icon(iconoIn, color: Colors.indigo),
      label: Text(label),
    );
  }
}
