// lib/control/tabs/control_summary_tab.dart
//
// Pestaña de RESUMEN del Control.
//
// Muestra un dashboard con metricas clave:
//   - Vehiculos activos
//   - Choferes registrados
//   - Lineas gestionadas
//   - Multas pendientes / pagadas / anuladas
//   - Total a cobrar en multas pendientes (Bs.)
//   - Avisos publicados
//
// Se actualiza automaticamente cada 30 segundos y tiene un boton de
// refresco manual.

import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/transit_service.dart';
import '../services/control_scope_service.dart';
import '../services/tarifa_service.dart';
import '../utils/formatters.dart';
import '../widgets/empty_state.dart';

/// Intervalo de auto-refresh del resumen.
const Duration _autoRefreshInterval = Duration(seconds: 30);

class ControlSummaryTab extends StatefulWidget {
  const ControlSummaryTab({super.key});

  @override
  State<ControlSummaryTab> createState() => _ControlSummaryTabState();
}

class _ControlSummaryTabState extends State<ControlSummaryTab> {
  final TransitService _transit = TransitService();
  final ControlScopeService _scope = ControlScopeService();
  final TarifaService _tarifa = TarifaService();
  Timer? _timer;
  DateTime? _lastUpdate;
  bool _loading = true;
  String? _error;

  // Metricas.
  int _vehiculosActivos = 0;
  int _choferesTotal = 0;
  int _lineasGestionadas = 0;
  int _multasPendientes = 0;
  int _multasPagadas = 0;
  int _multasAnuladas = 0;
  double _totalPorCobrar = 0;
  int _avisosPublicados = 0;
  List<Map<String, dynamic>> _tarifas = [];

  @override
  void initState() {
    super.initState();
    _load();
    // Auto-refresh cada 30 segundos.
    _timer = Timer.periodic(_autoRefreshInterval, (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      // Carga paralela de todas las metricas + tarifas.
      final results = await Future.wait<List<Map<String, dynamic>>>([
        _scope.activeVehicles(),
        _scope.choferes(),
        _transit.myManagedLines(),
        _transit.finesIssuedByMe(),
        _transit.myAvisos(),
        _tarifa.tarifasActivas(),
      ]);

      final vehiculos = results[0];
      final choferes = results[1];
      final lineas = results[2];
      final multas = results[3];
      final avisos = results[4];
      final tarifas = results[5];

      // Calcular contadores de multas.
      int pendientes = 0, pagadas = 0, anuladas = 0;
      double porCobrar = 0;
      for (final m in multas) {
        final estado = (m['estado'] as String?) ?? 'pendiente';
        final monto = _toDouble(m['monto']) ?? 0;
        switch (estado) {
          case 'pendiente':
            pendientes++;
            porCobrar += monto;
            break;
          case 'pagada':
            pagadas++;
            break;
          case 'anulada':
            anuladas++;
            break;
        }
      }

      if (!mounted) return;
      setState(() {
        _vehiculosActivos = vehiculos.length;
        _choferesTotal = choferes.length;
        _lineasGestionadas = lineas.length;
        _multasPendientes = pendientes;
        _multasPagadas = pagadas;
        _multasAnuladas = anuladas;
        _totalPorCobrar = porCobrar;
        _avisosPublicados = avisos.length;
        _tarifas = tarifas;
        _lastUpdate = DateTime.now();
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  double? _toDouble(dynamic v) {
    if (v == null) return null;
    if (v is double) return v.isFinite ? v : null;
    if (v is int) return v.toDouble();
    final parsed = double.tryParse(v.toString());
    if (parsed != null && !parsed.isFinite) return null;
    return parsed;
  }

  /// Icono sugerido para cada tipo de tarifa.
  IconData _iconoTipoTarifa(String tipo) {
    switch (tipo) {
      case 'normal':
        return Icons.person;
      case 'estudiante':
        return Icons.school;
      case 'tercera_edad':
        return Icons.elderly;
      case 'discapacidad':
        return Icons.accessible;
      default:
        return Icons.price_change;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _lastUpdate == null) {
      return const LoadingState(label: 'Cargando resumen…');
    }
    if (_error != null && _lastUpdate == null) {
      return ErrorState(error: _error!, onRetry: _load);
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _Header(
            lastUpdate: _lastUpdate,
            loading: _loading,
            onRefresh: _load,
          ),
          const SizedBox(height: 16),
          // Banner principal con gradiente mostrando metricas clave.
          _HeroBanner(
            vehiculos: _vehiculosActivos,
            choferes: _choferesTotal,
            lineas: _lineasGestionadas,
            porCobrar: _totalPorCobrar,
          ),
          const SizedBox(height: 16),
          // Fila 1: Vehiculos y Choferes.
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  icon: Icons.directions_bus,
                  label: 'Vehículos activos',
                  value: '$_vehiculosActivos',
                  color: const Color(0xFF1976D2),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MetricCard(
                  icon: Icons.people_alt,
                  label: 'Choferes',
                  value: '$_choferesTotal',
                  color: const Color(0xFF388E3C),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Fila 2: Lineas y Avisos.
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  icon: Icons.alt_route,
                  label: 'Líneas gestionadas',
                  value: '$_lineasGestionadas',
                  color: const Color(0xFF7B1FA2),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MetricCard(
                  icon: Icons.campaign,
                  label: 'Avisos publicados',
                  value: '$_avisosPublicados',
                  color: const Color(0xFF0097A7),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          // Seccion de multas.
          const _SectionTitle(title: 'Multas emitidas'),
          const SizedBox(height: 12),
          // === PIE CHART de multas por estado ===
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: _MultasBarChart(
                  pendientes: _multasPendientes,
                  pagadas: _multasPagadas,
                  anuladas: _multasAnuladas,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: _MultasPieChart(
                  pendientes: _multasPendientes,
                  pagadas: _multasPagadas,
                  anuladas: _multasAnuladas,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  icon: Icons.pending_actions,
                  label: 'Pendientes',
                  value: '$_multasPendientes',
                  color: const Color(0xFFEF6C00),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MetricCard(
                  icon: Icons.check_circle,
                  label: 'Pagadas',
                  value: '$_multasPagadas',
                  color: const Color(0xFF388E3C),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MetricCard(
                  icon: Icons.cancel,
                  label: 'Anuladas',
                  value: '$_multasAnuladas',
                  color: Colors.grey,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Total por cobrar - tarjeta destacada.
          _BigCard(
            icon: Icons.account_balance_wallet,
            label: 'Total por cobrar en multas pendientes',
            value: Formatters.bs(_totalPorCobrar),
            color: const Color(0xFFC62828),
          ),
          const SizedBox(height: 24),
          // Seccion de tarifas.
          const _SectionTitle(title: 'Tarifas vigentes'),
          const SizedBox(height: 12),
          if (_tarifas.isEmpty)
            const Card(
              child: ListTile(
                leading: Icon(Icons.price_change, color: Colors.grey),
                title: Text('Sin tarifas configuradas'),
                subtitle: Text(
                  'El administrador debe crear tarifas en el panel de admin.',
                ),
              ),
            )
          else
            ..._tarifas.map((t) {
              final tipo = (t['tipo'] as String?) ?? 'normal';
              final monto = _toDouble(t['monto']) ?? 0;
              final descripcion =
                  (t['descripcion'] as String?) ?? '';
              return Card(
                child: ListTile(
                  leading: Icon(
                    _iconoTipoTarifa(tipo),
                    color: const Color(0xFF00838F),
                  ),
                  title: Text(
                    '${tipo[0].toUpperCase()}${tipo.substring(1)}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: descripcion.isEmpty ? null : Text(descripcion),
                  trailing: Text(
                    Formatters.bs(monto),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF00838F),
                    ),
                  ),
                ),
              );
            }),
          const SizedBox(height: 16),
          if (_error != null)
            Card(
              color: Colors.amber.shade50,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const Icon(Icons.warning, color: Colors.orange),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Última recarga parcial con error: $_error',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              'Auto-refresh cada ${_autoRefreshInterval.inSeconds} s',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

/// Banner principal con gradiente azul mostrando las 4 metricas mas
/// importantes en grande. Es lo primero que ve el usuario al abrir el
/// resumen, da un impacto visual fuerte.
class _HeroBanner extends StatelessWidget {
  const _HeroBanner({
    required this.vehiculos,
    required this.choferes,
    required this.lineas,
    required this.porCobrar,
  });

  final int vehiculos;
  final int choferes;
  final int lineas;
  final double porCobrar;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1565C0),
            Color(0xFF0D47A1),
            Color(0xFF1A237E),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.blue.shade900.withValues(alpha: 0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.dashboard, color: Colors.white70, size: 18),
              const SizedBox(width: 8),
              Text(
                'Resumen general',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Colors.white70,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Grid 2x2 de metricas grandes.
          Row(
            children: [
              Expanded(
                child: _HeroMetric(
                  label: 'Vehículos',
                  value: '$vehiculos',
                  icon: Icons.directions_bus,
                ),
              ),
              Expanded(
                child: _HeroMetric(
                  label: 'Choferes',
                  value: '$choferes',
                  icon: Icons.people_alt,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _HeroMetric(
                  label: 'Líneas',
                  value: '$lineas',
                  icon: Icons.alt_route,
                ),
              ),
              Expanded(
                child: _HeroMetric(
                  label: 'Por cobrar',
                  value: 'Bs. ${porCobrar.toStringAsFixed(0)}',
                  icon: Icons.account_balance_wallet,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: Colors.white70, size: 22),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white60,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.lastUpdate,
    required this.loading,
    required this.onRefresh,
  });

  final DateTime? lastUpdate;
  final bool loading;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final fmt = lastUpdate == null
        ? '—'
        : '${lastUpdate!.hour.toString().padLeft(2, '0')}:'
            '${lastUpdate!.minute.toString().padLeft(2, '0')}:'
            '${lastUpdate!.second.toString().padLeft(2, '0')}';
    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            const Icon(Icons.dashboard, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Resumen del Control',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    'Última actualización: $fmt',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (loading)
              const Padding(
                padding: EdgeInsets.only(right: 12),
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            IconButton(
              tooltip: 'Actualizar ahora',
              icon: const Icon(Icons.refresh),
              onPressed: onRefresh,
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 24),
                const Spacer(),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              value,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _BigCard extends StatelessWidget {
  const _BigCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 4,
      color: color,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Icon(icon, color: Colors.white, size: 40),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(width: 8),
        const Expanded(child: Divider()),
      ],
    );
  }
}

/// Grafico de barras horizontal que muestra la distribucion de multas
/// por estado (pendientes, pagadas, anuladas). Sin librerias externas,
/// usa Container con altura proporcional.
class _MultasBarChart extends StatelessWidget {
  const _MultasBarChart({
    required this.pendientes,
    required this.pagadas,
    required this.anuladas,
  });

  final int pendientes;
  final int pagadas;
  final int anuladas;

  @override
  Widget build(BuildContext context) {
    final total = pendientes + pagadas + anuladas;
    if (total == 0) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Icon(Icons.bar_chart, size: 32, color: Colors.grey.shade400),
              const SizedBox(height: 8),
              Text(
                'Sin multas para graficar',
                style: TextStyle(color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      );
    }

    // Porcentajes.
    final pPend = pendientes / total;
    final pPag = pagadas / total;
    final pAnu = anuladas / total;

    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.bar_chart,
                    size: 18, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  'Distribución por estado',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const Spacer(),
                Text(
                  'Total: $total',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Barra horizontal apilada.
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 32,
                child: Row(
                  children: [
                    if (pendientes > 0)
                      Expanded(
                        flex: (pPend * 100).round().clamp(1, 100),
                        child: Container(
                          color: const Color(0xFFEF6C00),
                          child: Center(
                            child: Text(
                              '$pendientes',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (pagadas > 0)
                      Expanded(
                        flex: (pPag * 100).round().clamp(1, 100),
                        child: Container(
                          color: const Color(0xFF388E3C),
                          child: Center(
                            child: Text(
                              '$pagadas',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (anuladas > 0)
                      Expanded(
                        flex: (pAnu * 100).round().clamp(1, 100),
                        child: Container(
                          color: Colors.grey,
                          child: Center(
                            child: Text(
                              '$anuladas',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            // Leyenda con porcentajes.
            Row(
              children: [
                _ChartLegend(
                  color: const Color(0xFFEF6C00),
                  label: 'Pendientes',
                  count: pendientes,
                  percent: pPend,
                ),
                const SizedBox(width: 12),
                _ChartLegend(
                  color: const Color(0xFF388E3C),
                  label: 'Pagadas',
                  count: pagadas,
                  percent: pPag,
                ),
                const SizedBox(width: 12),
                _ChartLegend(
                  color: Colors.grey,
                  label: 'Anuladas',
                  count: anuladas,
                  percent: pAnu,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ChartLegend extends StatelessWidget {
  const _ChartLegend({
    required this.color,
    required this.label,
    required this.count,
    required this.percent,
  });

  final Color color;
  final String label;
  final int count;
  final double percent;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: const TextStyle(fontSize: 11),
                ),
                Text(
                  '${(percent * 100).toStringAsFixed(0)}%',
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Pie chart circular para mostrar distribucion de multas por estado.
/// Usa CustomPaint para dibujar los arcos sin librerias externas.
class _MultasPieChart extends StatelessWidget {
  const _MultasPieChart({
    required this.pendientes,
    required this.pagadas,
    required this.anuladas,
  });

  final int pendientes;
  final int pagadas;
  final int anuladas;

  @override
  Widget build(BuildContext context) {
    final total = pendientes + pagadas + anuladas;
    if (total == 0) {
      return Card(
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Icon(Icons.pie_chart_outline,
                  size: 48, color: Colors.grey.shade400),
              const SizedBox(height: 8),
              Text(
                'Sin datos',
                style: TextStyle(color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.pie_chart,
                    size: 16, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 6),
                Text(
                  'Proporción',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Center(
              child: SizedBox(
                width: 100,
                height: 100,
                child: CustomPaint(
                  painter: _PiePainter(
                    pendientes: pendientes,
                    pagadas: pagadas,
                    anuladas: anuladas,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$total',
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Text(
                          'total',
                          style: TextStyle(fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PiePainter extends CustomPainter {
  _PiePainter({
    required this.pendientes,
    required this.pagadas,
    required this.anuladas,
  });

  final int pendientes;
  final int pagadas;
  final int anuladas;

  @override
  void paint(Canvas canvas, Size size) {
    final total = pendientes + pagadas + anuladas;
    if (total == 0) return;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    double startAngle = -90.0 * 3.14159 / 180; // empezar arriba

    final segments = [
      (count: pendientes, color: const Color(0xFFEF6C00)),
      (count: pagadas, color: const Color(0xFF388E3C)),
      (count: anuladas, color: Colors.grey),
    ];

    for (final seg in segments) {
      if (seg.count == 0) continue;
      final sweepAngle = (seg.count / total) * 2 * 3.14159;
      final paint = Paint()
        ..color = seg.color
        ..style = PaintingStyle.fill;
      canvas.drawArc(rect, startAngle, sweepAngle, true, paint);
      startAngle += sweepAngle;
    }

    // Circulo blanco central para efecto dona.
    final innerPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius * 0.55, innerPaint);
  }

  @override
  bool shouldRepaint(covariant _PiePainter oldDelegate) {
    return oldDelegate.pendientes != pendientes ||
        oldDelegate.pagadas != pagadas ||
        oldDelegate.anuladas != anuladas;
  }
}
