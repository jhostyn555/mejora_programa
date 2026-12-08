// lib/control/tabs/control_map_tab.dart
//
// Pestaña del mapa de Control.
//
// v19 - Arquitectura SIMPLIFICADA para garantizar cero bloqueos:
//   - ELIMINADO el stream realtime (watchActiveVehicles) del mapa.
//     El stream causaba reconstrucciones del FlutterMap que bloqueaban
//     los gestos (zoom, pan) en web, incluso con ValueNotifier y
//     widgets separados. flutter_map en web no maneja bien los updates.
//   - Ahora el mapa es ESTÁTICO: carga paradas, checkpoints, rutas y
//     vehículos una sola vez al abrir la pestaña. No hay reconstrucciones
//     automáticas.
//   - Botón "Actualizar vehículos" para refrescar manualmente.
//   - Los vehículos en tiempo real se ven en la pestaña "Vehículos"
//     (lista) y en el resumen (contador).
//   - Al seleccionar una línea: solo se actualizan los layers via
//     ValueNotifier, sin tocar el FlutterMap.
//
// Ventajas:
//   - Cero bloqueos de gestos.
//   - Carga rápida (sin subscripción a stream).
//   - Comportamiento predecible.
//   - El usuario controla cuándo actualizar.

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../utils/map_constants.dart';
import '../widgets/empty_state.dart';
import '../widgets/vehicle_marker.dart';
import '../widgets/vehicle_detail_sheet.dart';
import '../widgets/route_polyline_builder.dart';
import '../widgets/rutas_alternas_dialog.dart';
import '../services/control_map_service.dart';
import '../services/control_scope_service.dart';
import '../../services/transit_service.dart';

class ControlMapTab extends StatefulWidget {
  const ControlMapTab({super.key});

  @override
  State<ControlMapTab> createState() => _ControlMapTabState();
}

class _ControlMapTabState extends State<ControlMapTab> {
  final TransitService _transit = TransitService();
  final ControlScopeService _scope = ControlScopeService();
  final ControlMapService _mapService = ControlMapService();
  final MapController _mapController = MapController();

  // === ESTADO INMUTABLE después de carga inicial ===
  // Estos campos se cargan UNA SOLA VEZ al abrir la pestaña.
  // Después de eso, el widget NO hace setState automáticamente.
  // Solo setState cuando el usuario presiona "Actualizar".
  List<Map<String, dynamic>> _lineas = [];
  final Map<int, List<Map<String, dynamic>>> _rutasPorLinea = {};
  final Map<int, List<Polyline>> _polylinesPorRuta = {};
  final Map<int, Set<int>> _rutasActivasPorLinea = {};
  final Map<int, List<Marker>> _paradasPorLinea = {};
  final Map<int, List<Marker>> _checkpointsPorLinea = {};
  final List<Marker> _vehicleMarkers = [];

  // === LAYERS ACTIVOS (se actualizan via setState solo al seleccionar línea) ===
  // Estos se reconstruyen solo cuando el usuario cambia la selección.
  List<Polyline> _routePolylines = const [];
  List<Marker> _stopMarkers = const [];
  List<Marker> _checkpointMarkers = const [];

  // Estado UI mínimo.
  Map<String, dynamic>? _lineaSeleccionada;
  bool _cargando = true;
  bool _cargandoRutas = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargarTodo();
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  /// Carga TODO una sola vez: líneas, paradas, checkpoints, vehículos.
  /// Sin subscripción a stream. Sin actualizaciones automáticas.
  Future<void> _cargarTodo() async {
    try {
      // Cargar todo en paralelo: líneas, vehículos, y por cada línea
      // sus paradas y checkpoints.
      final lines = await _transit.myManagedLines();
      final vehicles = await _scope.activeVehicles();

      // Cargar paradas y checkpoints de cada línea en paralelo.
      final geometriaFutures = lines.map((line) async {
        final idLinea = line['id_linea'];
        final idLineaInt =
            idLinea is int ? idLinea : int.tryParse('$idLinea');
        if (idLineaInt == null) return;

        try {
          final results = await Future.wait([
            _mapService.stopsForLine(idLineaInt),
            _mapService.checkpointsForLine(idLineaInt),
          ]);
          final stopsRaw = results[0];
          final checkpointsRaw = results[1];

          final stopMarkers = <Marker>[];
          for (final s in stopsRaw) {
            final lat = _toDouble(s['latitud']);
            final lng = _toDouble(s['longitud']);
            if (lat == null || lng == null) continue;
            if (!lat.isFinite || !lng.isFinite) continue;
            if (lat < -90 || lat > 90 || lng < -180 || lng > 180) continue;
            final nombre = (s['nombre'] as String?) ?? 'Parada';
            stopMarkers.add(Marker(
              point: LatLng(lat, lng),
              width: 30,
              height: 30,
              child: Tooltip(
                message: nombre,
                child: const Icon(
                  Icons.place,
                  color: Color(0xFF1976D2),
                  size: 24,
                ),
              ),
            ));
          }

          final checkpointMarkers = <Marker>[];
          for (final c in checkpointsRaw) {
            final lat = _toDouble(c['latitud']);
            final lng = _toDouble(c['longitud']);
            if (lat == null || lng == null) continue;
            if (!lat.isFinite || !lng.isFinite) continue;
            if (lat < -90 || lat > 90 || lng < -180 || lng > 180) continue;
            final nombre = (c['nombre'] as String?) ?? 'Punto de control';
            checkpointMarkers.add(Marker(
              point: LatLng(lat, lng),
              width: 30,
              height: 30,
              child: Tooltip(
                message: nombre,
                child: const Icon(
                  Icons.flag,
                  color: Color(0xFFD32F2F),
                  size: 24,
                ),
              ),
            ));
          }

          _paradasPorLinea[idLineaInt] = stopMarkers;
          _checkpointsPorLinea[idLineaInt] = checkpointMarkers;
        } catch (_) {}
      }).toList();
      await Future.wait(geometriaFutures);

      // Cargar markers de vehículos (estáticos, una sola vez).
      final vehicleMarkers = <Marker>[];
      for (final v in vehicles) {
        final lat = _toDouble(v['latitud']);
        final lng = _toDouble(v['longitud']);
        if (lat == null || lng == null) continue;
        if (!lat.isFinite || !lng.isFinite) continue;
        final placa = (v['placa'] as String?) ?? '—';
        final activo = v['activo'] == true;
        vehicleMarkers.add(Marker(
          point: LatLng(lat, lng),
          width: 80,
          height: 40,
          child: VehicleMarker(
            placa: placa,
            selected: false,
            online: activo,
            onTap: () => _showVehicleDetail(v),
          ),
        ));
      }

      if (!mounted) return;
      setState(() {
        _lineas = lines;
        _vehicleMarkers
          ..clear()
          ..addAll(vehicleMarkers);
        _cargando = false;
      });

      // Mostrar todo por defecto.
      _actualizarLayers();
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _cargando = false;
        });
      }
    }
  }

  /// Actualiza los layers activos según la línea seleccionada.
  /// Hace setState, pero SOLO se llama cuando el usuario cambia la
  /// selección o presiona actualizar. Nunca automático.
  void _actualizarLayers() {
    final nuevasPolylines = <Polyline>[];
    final nuevasParadas = <Marker>[];
    final nuevosCheckpoints = <Marker>[];

    if (_lineaSeleccionada == null) {
      _paradasPorLinea.forEach((_, markers) => nuevasParadas.addAll(markers));
      _checkpointsPorLinea
          .forEach((_, markers) => nuevosCheckpoints.addAll(markers));
    } else {
      final idLinea = _lineaSeleccionada!['id_linea'];
      final idLineaInt =
          idLinea is int ? idLinea : int.tryParse('$idLinea');
      if (idLineaInt != null) {
        nuevasParadas.addAll(_paradasPorLinea[idLineaInt] ?? []);
        nuevosCheckpoints.addAll(_checkpointsPorLinea[idLineaInt] ?? []);

        final activas = _rutasActivasPorLinea[idLineaInt] ?? <int>{};
        for (final idRuta in activas) {
          final polylines = _polylinesPorRuta[idRuta];
          if (polylines != null) {
            nuevasPolylines.addAll(polylines);
          }
        }
      }
    }

    setState(() {
      _routePolylines = nuevasPolylines;
      _stopMarkers = nuevasParadas;
      _checkpointMarkers = nuevosCheckpoints;
    });
  }

  Future<List<Map<String, dynamic>>> _ensureRutasDeLinea(
      int idLineaInt) async {
    if (_rutasPorLinea.containsKey(idLineaInt)) {
      return _rutasPorLinea[idLineaInt]!;
    }
    final rutas = await _mapService.rutasDeLinea(idLineaInt);
    _rutasPorLinea[idLineaInt] = rutas;

    if (!_rutasActivasPorLinea.containsKey(idLineaInt)) {
      _rutasActivasPorLinea[idLineaInt] = rutas
          .map((r) {
            final id = r['id_ruta'];
            return id is int ? id : int.tryParse('$id') ?? -1;
          })
          .where((id) => id > 0)
          .toSet();
    }
    return rutas;
  }

  Future<void> _ensurePuntosDeRuta(int idRuta) async {
    if (_polylinesPorRuta.containsKey(idRuta)) return;

    try {
      final puntos = await _mapService.puntosDeRuta(idRuta);
      if (puntos.isEmpty) {
        _polylinesPorRuta[idRuta] = [];
        return;
      }
      _polylinesPorRuta[idRuta] = _buildPolylinesPorRuta(puntos);
    } catch (_) {
      _polylinesPorRuta[idRuta] = [];
    }
  }

  List<Polyline> _buildPolylinesPorRuta(List<Map<String, dynamic>> puntos) {
    final bySentido = <String, List<Map<String, dynamic>>>{};
    for (final p in puntos) {
      final s = (p['sentido'] as String?) ?? 'ida';
      bySentido.putIfAbsent(s, () => []).add(p);
    }

    final polylines = <Polyline>[];
    bySentido.forEach((sentido, list) {
      final pts = pointsToLatLng(list);
      if (pts.isEmpty) return;
      polylines.add(Polyline(
        points: pts,
        color: sentido == 'ida'
            ? const Color(0xFF1565C0)
            : const Color(0xFFEF6C00),
        strokeWidth: 5.0,
        borderColor: Colors.white,
        borderStrokeWidth: 1.5,
      ));
    });
    return polylines;
  }

  Future<void> _cargarRutasDeLineaSeleccionada() async {
    if (_lineaSeleccionada == null) return;
    final idLinea = _lineaSeleccionada!['id_linea'];
    final idLineaInt =
        idLinea is int ? idLinea : int.tryParse('$idLinea');
    if (idLineaInt == null) return;

    setState(() => _cargandoRutas = true);
    try {
      final rutas = await _ensureRutasDeLinea(idLineaInt);
      final activas = _rutasActivasPorLinea[idLineaInt] ?? <int>{};
      await Future.wait(
        rutas.map((r) {
          final idRuta = r['id_ruta'];
          final idRutaInt =
              idRuta is int ? idRuta : int.tryParse('$idRuta') ?? -1;
          if (idRutaInt <= 0 || !activas.contains(idRutaInt)) {
            return Future.value();
          }
          return _ensurePuntosDeRuta(idRutaInt);
        }),
      );
      _actualizarLayers();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al cargar rutas: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _cargandoRutas = false);
    }
  }

  Future<void> _abrirRutasAlternas() async {
    if (_lineaSeleccionada == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecciona una línea primero.')),
      );
      return;
    }
    final idLinea = _lineaSeleccionada!['id_linea'];
    final idLineaInt =
        idLinea is int ? idLinea : int.tryParse('$idLinea') ?? 0;
    final rutasActivasActual =
        _rutasActivasPorLinea[idLineaInt] ?? <int>{};

    final rutas = await _ensureRutasDeLinea(idLineaInt);
    if (!mounted) return;

    final result = await showDialog<SeleccionRutas>(
      context: context,
      builder: (_) => RutasAlternasDialog(
        linea: _lineaSeleccionada!,
        rutasActivasInicial: rutasActivasActual,
        rutasPrecargadas: rutas,
      ),
    );

    if (result != null && mounted) {
      _rutasActivasPorLinea[idLineaInt] = result.rutasActivas;
      await Future.wait(
        result.rutasActivas.map(_ensurePuntosDeRuta),
      );
      _actualizarLayers();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.rutasActivas.isEmpty
                  ? 'Ninguna ruta seleccionada.'
                  : '${result.rutasActivas.length} ruta(s) visible(s).',
            ),
          ),
        );
      }
    }
  }

  /// Cuando el usuario selecciona una línea en el dropdown.
  /// Hace setState para actualizar _lineaSeleccionada, lo cual reconstruye
  /// el widget. PERO ahora el FlutterMap es completamente estático (sin
  /// stream), así que la reconstrucción es rápida y no bloquea los gestos.
  void _onLineaChanged(Map<String, dynamic>? linea) async {
    setState(() {
      _lineaSeleccionada = linea;
    });
    _actualizarLayers();

    if (linea != null) {
      await _cargarRutasDeLineaSeleccionada();
      final idLinea = linea['id_linea'];
      final idLineaInt =
          idLinea is int ? idLinea : int.tryParse('$idLinea');
      if (idLineaInt != null) {
        final paradas = _paradasPorLinea[idLineaInt];
        if (paradas != null && paradas.isNotEmpty) {
          _mapController.move(paradas.first.point, 14.0);
        }
      }
    } else {
      _mapController.move(
        MapConstants.initialCenter,
        MapConstants.initialZoom,
      );
    }
  }

  /// Refresca manualmente los vehículos (botón "Actualizar").
  Future<void> _refrescarVehiculos() async {
    try {
      final vehicles = await _scope.activeVehicles();
      final vehicleMarkers = <Marker>[];
      for (final v in vehicles) {
        final lat = _toDouble(v['latitud']);
        final lng = _toDouble(v['longitud']);
        if (lat == null || lng == null) continue;
        if (!lat.isFinite || !lng.isFinite) continue;
        final placa = (v['placa'] as String?) ?? '—';
        final activo = v['activo'] == true;
        vehicleMarkers.add(Marker(
          point: LatLng(lat, lng),
          width: 80,
          height: 40,
          child: VehicleMarker(
            placa: placa,
            selected: false,
            online: activo,
            onTap: () => _showVehicleDetail(v),
          ),
        ));
      }
      if (!mounted) return;
      setState(() {
        _vehicleMarkers
          ..clear()
          ..addAll(vehicleMarkers);
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${vehicles.length} vehículo(s) actualizado(s).'),
            duration: const Duration(seconds: 1),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al actualizar: $e')),
        );
      }
    }
  }

  void _showVehicleDetail(Map<String, dynamic> v) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => VehicleDetailSheet(vehicle: v),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) {
      return const LoadingState(label: 'Cargando mapa…');
    }
    if (_error != null) {
      return ErrorState(
        error: _error!,
        onRetry: () {
          setState(() {
            _error = null;
            _cargando = true;
          });
          _cargarTodo();
        },
      );
    }

    final nombreLinea = _lineaSeleccionada == null
        ? 'Todas las líneas'
        : (_lineaSeleccionada!['nombre_linea'] as String?) ??
            'Línea ${_lineaSeleccionada!['id_linea']}';

    return Stack(
      children: [
        // === FLUTTERMAP ESTÁTICO ===
        // No hay stream, no hay updates automáticos. Los gestos funcionan
        // perfectamente porque el widget nunca se reconstruye por si solo.
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: MapConstants.initialCenter,
            initialZoom: MapConstants.initialZoom,
            minZoom: MapConstants.minZoom,
            maxZoom: MapConstants.maxZoom,
          ),
          children: [
            TileLayer(
              urlTemplate: MapConstants.osmUrlTemplate,
              subdomains: MapConstants.osmSubdomains,
              userAgentPackageName: MapConstants.userAgentPackageName,
            ),
            if (_routePolylines.isNotEmpty)
              PolylineLayer(polylines: _routePolylines),
            if (_stopMarkers.isNotEmpty)
              MarkerLayer(markers: _stopMarkers),
            if (_checkpointMarkers.isNotEmpty)
              MarkerLayer(markers: _checkpointMarkers),
            if (_vehicleMarkers.isNotEmpty)
              MarkerLayer(markers: _vehicleMarkers),
          ],
        ),
        // Header con dropdown + botones.
        Positioned(
          top: 12,
          left: 12,
          right: 12,
          child: _MapHeader(
            lineas: _lineas,
            lineaSeleccionada: _lineaSeleccionada,
            nombreLinea: nombreLinea,
            onLineaChanged: _onLineaChanged,
            onRutasAlternas: _abrirRutasAlternas,
            onRefrescar: _refrescarVehiculos,
            cargandoRutas: _cargandoRutas,
            totalParadas: _stopMarkers.length,
            totalRutas: _routePolylines.length,
            totalVehiculos: _vehicleMarkers.length,
          ),
        ),
        // Indicador de "sin datos".
        if (_lineaSeleccionada != null &&
            _stopMarkers.isEmpty &&
            _checkpointMarkers.isEmpty)
          Positioned(
            bottom: 70,
            left: 12,
            right: 12,
            child: Card(
              color: Colors.orange.shade50,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(Icons.warning, color: Colors.orange.shade700),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Esta línea no tiene paradas ni checkpoints '
                        'registrados en Supabase. Ejecuta los seeds SQL '
                        'correspondientes.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.orange.shade900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Positioned(
          bottom: 16,
          left: 12,
          child: _MapLegend(),
        ),
        Positioned(
          bottom: 16,
          right: 12,
          child: FloatingActionButton.small(
            heroTag: 'control_map_recenter',
            onPressed: () {
              _mapController.move(
                MapConstants.initialCenter,
                MapConstants.initialZoom,
              );
            },
            child: const Icon(Icons.my_location),
          ),
        ),
      ],
    );
  }

  double? _toDouble(dynamic v) {
    if (v == null) return null;
    if (v is double) return v.isFinite ? v : null;
    if (v is int) return v.toDouble();
    final parsed = double.tryParse(v.toString());
    if (parsed != null && !parsed.isFinite) return null;
    return parsed;
  }
}

class _MapHeader extends StatelessWidget {
  const _MapHeader({
    required this.lineas,
    required this.lineaSeleccionada,
    required this.nombreLinea,
    required this.onLineaChanged,
    required this.onRutasAlternas,
    required this.onRefrescar,
    required this.cargandoRutas,
    required this.totalParadas,
    required this.totalRutas,
    required this.totalVehiculos,
  });

  final List<Map<String, dynamic>> lineas;
  final Map<String, dynamic>? lineaSeleccionada;
  final String nombreLinea;
  final ValueChanged<Map<String, dynamic>?> onLineaChanged;
  final VoidCallback onRutasAlternas;
  final VoidCallback onRefrescar;
  final bool cargandoRutas;
  final int totalParadas;
  final int totalRutas;
  final int totalVehiculos;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.filter_alt,
                    color: theme.colorScheme.primary, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Filtrar por línea',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.outline,
                        ),
                      ),
                      DropdownButtonHideUnderline(
                        child: DropdownButton<Map<String, dynamic>?>(
                          value: lineaSeleccionada,
                          isExpanded: true,
                          hint: Text(nombreLinea),
                          items: [
                            const DropdownMenuItem<Map<String, dynamic>?>(
                              value: null,
                              child: Text('Todas las líneas'),
                            ),
                            ...lineas.map((l) {
                              final nombre =
                                  (l['nombre_linea'] as String?) ??
                                  'Línea ${l['id_linea']}';
                              return DropdownMenuItem<Map<String, dynamic>?>(
                                value: l,
                                child: Text(
                                  nombre,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            }),
                          ],
                          onChanged: onLineaChanged,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                FilledButton.tonalIcon(
                  onPressed: onRutasAlternas,
                  icon: const Icon(Icons.alt_route, size: 18),
                  label: const Text('Rutas'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                if (cargandoRutas)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          width: 10,
                          height: 10,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Cargando rutas…',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 10,
                            color: theme.colorScheme.outline,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_circle,
                            size: 12, color: Colors.green.shade600),
                        const SizedBox(width: 4),
                        Text(
                          'Listo',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 10,
                            color: Colors.green.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                const Spacer(),
                Text(
                  '$totalRutas rutas · $totalParadas paradas · $totalVehiculos veh.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 10,
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Actualizar vehículos',
                  icon: const Icon(Icons.refresh, size: 18),
                  onPressed: onRefrescar,
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MapLegend extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Wrap(
          spacing: 14,
          runSpacing: 4,
          children: const [
            _LegendItem(
              icon: Icons.directions_bus,
              color: Color(0xFF1976D2),
              label: 'Vehículo',
            ),
            _LegendItem(
              icon: Icons.place,
              color: Color(0xFF1976D2),
              label: 'Parada',
            ),
            _LegendItem(
              icon: Icons.flag,
              color: Color(0xFFD32F2F),
              label: 'Control',
            ),
            _LegendItem(
              icon: Icons.linear_scale,
              color: Color(0xFF1565C0),
              label: 'Ida (blanco)',
            ),
            _LegendItem(
              icon: Icons.linear_scale,
              color: Color(0xFFEF6C00),
              label: 'Vuelta (rojo)',
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.icon,
    required this.color,
    required this.label,
  });
  final IconData icon;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 11)),
      ],
    );
  }
}
