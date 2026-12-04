// lib/control/tabs/control_map_tab.dart
//
// Pestaña principal del mapa de Control.
//
// v17 - Fix definitivo del bloqueo al seleccionar línea:
//   - PolylineLayer, MarkerLayer de paradas y MarkerLayer de checkpoints
//     ahora son widgets SEPARADOS que escuchan ValueNotifier.
//   - Cuando se selecciona una línea, solo se reconstruyen esos layers,
//     NO el FlutterMap padre. Los gestos nunca se ven afectados.
//   - Mantiene el _VehicleMarkersLayer separado de v16.
//   - Las paradas ahora muestran nombre al hacer tap (PopupMarker).

import 'dart:async';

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
import '../../services/transit_service.dart';

/// Pestaña del mapa con vehículos en vivo, rutas, paradas y checkpoints.
class ControlMapTab extends StatefulWidget {
  const ControlMapTab({super.key});

  @override
  State<ControlMapTab> createState() => _ControlMapTabState();
}

class _ControlMapTabState extends State<ControlMapTab> {
  final TransitService _transit = TransitService();
  final ControlMapService _mapService = ControlMapService();
  final MapController _mapController = MapController();

  // === ValueNotifiers para layers separados ===
  // Cada layer escucha su propio notifier. Cuando cambian los datos,
  // solo ese layer se reconstruye, NO el FlutterMap padre.
  // Esto evita el bloqueo de gestos al seleccionar una línea.
  final ValueNotifier<List<Polyline>> _polylinesNotifier =
      ValueNotifier<List<Polyline>>(const []);
  final ValueNotifier<List<Marker>> _paradasNotifier =
      ValueNotifier<List<Marker>>(const []);
  final ValueNotifier<List<Marker>> _checkpointsNotifier =
      ValueNotifier<List<Marker>>(const []);

  // Lineas gestionadas.
  List<Map<String, dynamic>> _lineas = [];

  // Linea seleccionada. null = todas.
  Map<String, dynamic>? _lineaSeleccionada;

  // Caches de rutas (metadata y puntos).
  final Map<int, List<Map<String, dynamic>>> _rutasPorLinea = {};
  final Map<int, List<Polyline>> _polylinesPorRuta = {};
  final Map<int, Set<int>> _rutasActivasPorLinea = {};

  // Paradas y checkpoints por id_linea (cache permanente).
  final Map<int, List<Marker>> _paradasPorLinea = {};
  final Map<int, List<Marker>> _checkpointsPorLinea = {};

  // Estado de carga.
  bool _cargandoLineas = true;
  bool _cargandoGeometria = true;
  String? _error;
  int? _selectedVehicleId;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  @override
  void dispose() {
    _polylinesNotifier.dispose();
    _paradasNotifier.dispose();
    _checkpointsNotifier.dispose();
    _mapController.dispose();
    super.dispose();
  }

  /// Carga las lineas primero (rapido), muestra el mapa base, y luego
  /// carga paradas/checkpoints en paralelo.
  Future<void> _bootstrap() async {
    try {
      final lines = await _transit.myManagedLines();
      if (!mounted) return;
      setState(() {
        _lineas = lines;
        _cargandoLineas = false;
      });

      await _loadParadasYCheckpoints(lines);
      if (!mounted) return;
      setState(() => _cargandoGeometria = false);

      _rebuildLayers();
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _cargandoLineas = false;
          _cargandoGeometria = false;
        });
      }
    }
  }

  /// Carga paradas y checkpoints de todas las lineas EN PARALELO.
  Future<void> _loadParadasYCheckpoints(
      List<Map<String, dynamic>> lines) async {
    final futures = lines.map((line) async {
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
            width: 28,
            height: 28,
            child: Tooltip(
              message: nombre,
              child: const Icon(
                Icons.place,
                color: Color(0xFF1976D2),
                size: 22,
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
            width: 28,
            height: 28,
            child: Tooltip(
              message: nombre,
              child: const Icon(
                Icons.flag,
                color: Color(0xFFD32F2F),
                size: 22,
              ),
            ),
          ));
        }

        _paradasPorLinea[idLineaInt] = stopMarkers;
        _checkpointsPorLinea[idLineaInt] = checkpointMarkers;
      } catch (_) {
        // Si una linea falla, continuamos con las demas.
      }
    }).toList();

    await Future.wait(futures);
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
            ? const Color(0xFF1565C0) // azul ida (letrero blanco)
            : const Color(0xFFEF6C00), // naranja vuelta (letrero rojo)
        strokeWidth: 5.0,
        borderColor: Colors.white,
        borderStrokeWidth: 1.5,
      ));
    });
    return polylines;
  }

  /// Reconstruye las capas activas. CRÍTICO: NO hace setState.
  /// Solo actualiza los ValueNotifiers, que disparan la reconstruccion
  /// EXCLUSIVAMENTE en los layers afectados, sin tocar el FlutterMap.
  void _rebuildLayers() {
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

    // Actualizar notifiers SIN setState. Solo estos layers se reconstruyen.
    _polylinesNotifier.value = nuevasPolylines;
    _paradasNotifier.value = nuevasParadas;
    _checkpointsNotifier.value = nuevosCheckpoints;
  }

  Future<void> _cargarRutasDeLineaSeleccionada() async {
    if (_lineaSeleccionada == null) return;
    final idLinea = _lineaSeleccionada!['id_linea'];
    final idLineaInt =
        idLinea is int ? idLinea : int.tryParse('$idLinea');
    if (idLineaInt == null) return;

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
      // Reconstruir layers SIN setState.
      _rebuildLayers();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al cargar rutas: $e')),
        );
      }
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
      _rebuildLayers();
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

  void _onLineaChanged(Map<String, dynamic>? linea) async {
    // Actualizar el dropdown inmediatamente (solo esto necesita setState).
    setState(() {
      _lineaSeleccionada = linea;
    });
    // Reconstruir layers SIN setState (usa notifiers).
    _rebuildLayers();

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

  void _showVehicleDetail(int id, Map<String, dynamic> v) {
    setState(() => _selectedVehicleId = id);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => VehicleDetailSheet(vehicle: v),
    ).whenComplete(() {
      if (mounted) setState(() => _selectedVehicleId = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_cargandoLineas) {
      return const LoadingState(label: 'Cargando líneas gestionadas…');
    }
    if (_error != null) {
      return ErrorState(
        error: _error!,
        onRetry: () {
          setState(() {
            _error = null;
            _cargandoLineas = true;
            _cargandoGeometria = true;
          });
          _bootstrap();
        },
      );
    }

    return Stack(
      children: [
        RepaintBoundary(
          child: FlutterMap(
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
              // === LAYERS SEPARADOS QUE ESCUCHAN NOTIFIERS ===
              // Cada uno se reconstruye solo cuando cambia su notifier,
              // sin afectar al FlutterMap padre.
              _PolylineLayerWidget(notifier: _polylinesNotifier),
              _MarkersLayerWidget(
                notifier: _paradasNotifier,
                emptyColor: const Color(0xFF1976D2),
              ),
              _MarkersLayerWidget(
                notifier: _checkpointsNotifier,
                emptyColor: const Color(0xFFD32F2F),
              ),
              // === VEHICULOS EN VIVO (widget separado, escucha stream) ===
              _VehicleMarkersLayer(
                transit: _transit,
                selectedVehicleId: _selectedVehicleId,
                onTap: _showVehicleDetail,
              ),
            ],
          ),
        ),
        Positioned(
          top: 12,
          left: 12,
          right: 12,
          child: _MapHeader(
            lineas: _lineas,
            lineaSeleccionada: _lineaSeleccionada,
            onLineaChanged: _onLineaChanged,
            onRutasAlternas: _abrirRutasAlternas,
            rutasActivasCount: _contarRutasActivas(),
            cargandoGeometria: _cargandoGeometria,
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

  int _contarRutasActivas() {
    if (_lineaSeleccionada == null) return 0;
    final idLinea = _lineaSeleccionada!['id_linea'];
    final idLineaInt =
        idLinea is int ? idLinea : int.tryParse('$idLinea');
    if (idLineaInt == null) return 0;
    return _rutasActivasPorLinea[idLineaInt]?.length ?? 0;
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

// =============================================================================
// LAYERS SEPARADOS QUE ESCUCHAN VALUE NOTIFIERS
// =============================================================================

/// PolylineLayer que se reconstruye solo cuando cambia el notifier.
/// No afecta al FlutterMap padre.
class _PolylineLayerWidget extends StatelessWidget {
  const _PolylineLayerWidget({required this.notifier});
  final ValueNotifier<List<Polyline>> notifier;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<Polyline>>(
      valueListenable: notifier,
      builder: (context, polylines, _) {
        if (polylines.isEmpty) return const SizedBox.shrink();
        return PolylineLayer(polylines: polylines);
      },
    );
  }
}

/// MarkerLayer generico que se reconstruye solo cuando cambia el notifier.
class _MarkersLayerWidget extends StatelessWidget {
  const _MarkersLayerWidget({
    required this.notifier,
    required this.emptyColor,
  });
  final ValueNotifier<List<Marker>> notifier;
  final Color emptyColor;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<Marker>>(
      valueListenable: notifier,
      builder: (context, markers, _) {
        if (markers.isEmpty) return const SizedBox.shrink();
        return MarkerLayer(markers: markers);
      },
    );
  }
}

// =============================================================================
// VEHICULOS EN VIVO (widget separado)
// =============================================================================

class _VehicleMarkersLayer extends StatefulWidget {
  const _VehicleMarkersLayer({
    required this.transit,
    required this.selectedVehicleId,
    required this.onTap,
  });

  final TransitService transit;
  final int? selectedVehicleId;
  final void Function(int id, Map<String, dynamic> v) onTap;

  @override
  State<_VehicleMarkersLayer> createState() => _VehicleMarkersLayerState();
}

class _VehicleMarkersLayerState extends State<_VehicleMarkersLayer> {
  final Map<int, Map<String, dynamic>> _vehicles = {};
  StreamSubscription<List<Map<String, dynamic>>>? _sub;
  Timer? _throttleTimer;
  bool _pendingUpdate = false;

  @override
  void initState() {
    super.initState();
    _cargarInicialYSubscribir();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _throttleTimer?.cancel();
    super.dispose();
  }

  Future<void> _cargarInicialYSubscribir() async {
    try {
      final initial = await widget.transit.activeVehicles();
      if (!mounted) return;
      setState(() {
        _vehicles
          ..clear()
          ..addEntries(
            initial.map((v) {
              final id = v['id_vehiculo'];
              final key = id is int ? id : int.tryParse('$id') ?? -1;
              return MapEntry(key, v);
            }),
          );
      });

      _sub = widget.transit.watchActiveVehicles().listen(
        _onVehicleUpdate,
        onError: (_) {},
      );
    } catch (_) {
      // Silencioso.
    }
  }

  void _onVehicleUpdate(List<Map<String, dynamic>> rows) {
    bool huboCambios = false;
    for (final r in rows) {
      final id = r['id_vehiculo'];
      final key = id is int ? id : int.tryParse('$id') ?? -1;
      if (key < 0) continue;
      final existing = _vehicles[key];
      if (existing != null) {
        if (existing['latitud'] != r['latitud'] ||
            existing['longitud'] != r['longitud']) {
          existing['latitud'] = r['latitud'];
          existing['longitud'] = r['longitud'];
          existing['activo'] = r['activo'];
          huboCambios = true;
        }
      } else {
        _vehicles[key] = Map<String, dynamic>.from(r)
          ..putIfAbsent('nombre_linea', () => null)
          ..putIfAbsent('nombre_chofer', () => null);
        huboCambios = true;
      }
    }
    final activeIds = rows
        .map((r) {
          final id = r['id_vehiculo'];
          return id is int ? id : int.tryParse('$id') ?? -1;
        })
        .where((id) => id >= 0)
        .toSet();
    final antes = _vehicles.length;
    _vehicles.removeWhere((id, _) => !activeIds.contains(id));
    if (_vehicles.length != antes) huboCambios = true;

    if (!huboCambios) return;

    if (_throttleTimer?.isActive ?? false) {
      _pendingUpdate = true;
      return;
    }
    _aplicarUpdate();
    _throttleTimer = Timer(const Duration(milliseconds: 500), () {
      if (_pendingUpdate) {
        _pendingUpdate = false;
        _aplicarUpdate();
      }
    });
  }

  void _aplicarUpdate() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (_vehicles.isEmpty) return const SizedBox.shrink();

    final markers = _vehicles.entries.map((entry) {
      final v = entry.value;
      final lat = _toDouble(v['latitud']);
      final lng = _toDouble(v['longitud']);
      final placa = (v['placa'] as String?) ?? '—';
      final activo = v['activo'] == true;
      final selected = widget.selectedVehicleId == entry.key;
      return Marker(
        point: LatLng(
          lat ?? MapConstants.initialCenter.latitude,
          lng ?? MapConstants.initialCenter.longitude,
        ),
        width: 80,
        height: 40,
        child: VehicleMarker(
          placa: placa,
          selected: selected,
          online: activo,
          onTap: () => widget.onTap(entry.key, v),
        ),
      );
    }).toList();

    return MarkerLayer(markers: markers);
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

// =============================================================================
// HEADER Y LEYENDA
// =============================================================================

class _MapHeader extends StatelessWidget {
  const _MapHeader({
    required this.lineas,
    required this.lineaSeleccionada,
    required this.onLineaChanged,
    required this.onRutasAlternas,
    required this.rutasActivasCount,
    required this.cargandoGeometria,
  });

  final List<Map<String, dynamic>> lineas;
  final Map<String, dynamic>? lineaSeleccionada;
  final ValueChanged<Map<String, dynamic>?> onLineaChanged;
  final VoidCallback onRutasAlternas;
  final int rutasActivasCount;
  final bool cargandoGeometria;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final nombreLinea = lineaSeleccionada == null
        ? 'Todas las líneas'
        : (lineaSeleccionada!['nombre_linea'] as String?) ??
            'Línea ${lineaSeleccionada!['id_linea']}';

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
                if (cargandoGeometria)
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
                          'Cargando paradas…',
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
                          'Datos cargados',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 10,
                            color: Colors.green.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                const Spacer(),
                if (lineaSeleccionada != null)
                  Text(
                    '$rutasActivasCount ruta(s)',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 10,
                    ),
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
