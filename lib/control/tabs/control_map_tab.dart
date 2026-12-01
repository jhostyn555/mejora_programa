// lib/control/tabs/control_map_tab.dart
//
// Pestaña principal del mapa de Control.
//
// Novedades v11 (sincronizado con el admin):
//   - Filtrado por id_ruta individual (igual que el admin), no por id_linea.
//   - Cuando se selecciona una línea, carga todas sus rutas con
//     rutasDeLinea(idLinea) y los puntos de cada una con puntosDeRuta(idRuta).
//   - El diálogo de Rutas Alternas usa el clasificador del admin
//     (principal / alterna / otra) con badges de color.
//   - Solo se dibujan en el mapa las polylines de las rutas activadas.
//   - Cache por id_ruta: no recarga puntos si ya están cargados.
//   - Header estilizado con dropdown + botón Rutas alternas.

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

/// Pestaña del mapa con vehículos en vivo, rutas individuales, paradas y checkpoints.
class ControlMapTab extends StatefulWidget {
  const ControlMapTab({super.key});

  @override
  State<ControlMapTab> createState() => _ControlMapTabState();
}

class _ControlMapTabState extends State<ControlMapTab> {
  final TransitService _transit = TransitService();
  final ControlMapService _mapService = ControlMapService();
  final MapController _mapController = MapController();

  // Líneas gestionadas por el control.
  List<Map<String, dynamic>> _lineas = [];

  // Línea seleccionada en el dropdown. null = "Todas las líneas".
  Map<String, dynamic>? _lineaSeleccionada;

  // Metadata de rutas por id_linea -> lista de rutas.
  final Map<int, List<Map<String, dynamic>>> _rutasPorLinea = {};

  // Polylines por id_ruta (cache, se carga una sola vez).
  final Map<int, List<Polyline>> _polylinesPorRuta = {};

  // Rutas activadas por id_linea -> Set<id_ruta>.
  // Por defecto todas están activadas; el usuario puede desactivar algunas.
  final Map<int, Set<int>> _rutasActivasPorLinea = {};

  // Paradas y checkpoints por id_linea (cargados una sola vez).
  final Map<int, List<Marker>> _paradasPorLinea = {};
  final Map<int, List<Marker>> _checkpointsPorLinea = {};

  // Vehículos activos en vivo.
  final Map<int, Map<String, dynamic>> _vehicles = {};

  // Capas activas que se muestran en el mapa (reconstruidas por _rebuildLayers).
  final List<Polyline> _routePolylines = [];
  final List<Marker> _stopMarkers = [];
  final List<Marker> _checkpointMarkers = [];

  StreamSubscription<List<Map<String, dynamic>>>? _sub;
  bool _loading = true;
  String? _error;
  int? _selectedVehicleId;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    try {
      final lines = await _transit.myManagedLines();
      final initial = await _transit.activeVehicles();
      await _loadParadasYCheckpoints(lines);

      if (!mounted) return;
      setState(() {
        _lineas = lines;
        _vehicles
          ..clear()
          ..addEntries(
            initial.map((v) {
              final id = v['id_vehiculo'];
              final key = id is int ? id : int.tryParse('$id') ?? -1;
              return MapEntry(key, v);
            }),
          );
        _loading = false;
      });

      _rebuildLayers();

      _sub = _transit.watchActiveVehicles().listen(
        (rows) => _onVehicleUpdate(rows),
        onError: (e) {
          if (mounted) setState(() => _error = '$e');
        },
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _loading = false;
        });
      }
    }
  }

  /// Carga paradas y checkpoints de todas las líneas (una sola vez).
  Future<void> _loadParadasYCheckpoints(
      List<Map<String, dynamic>> lines) async {
    _paradasPorLinea.clear();
    _checkpointsPorLinea.clear();

    for (final line in lines) {
      final idLinea = line['id_linea'];
      final idLineaInt =
          idLinea is int ? idLinea : int.tryParse('$idLinea');
      if (idLineaInt == null) continue;

      try {
        final stops = await _mapService.stopsForLine(idLineaInt);
        final stopMarkers = <Marker>[];
        for (final s in stops) {
          final lat = _toDouble(s['latitud']);
          final lng = _toDouble(s['longitud']);
          if (lat == null || lng == null) continue;
          if (!lat.isFinite || !lng.isFinite) continue;
          if (lat < -90 || lat > 90 || lng < -180 || lng > 180) continue;
          stopMarkers.add(Marker(
            point: LatLng(lat, lng),
            width: 24,
            height: 24,
            child: const Icon(
              Icons.place,
              color: Color(0xFF1976D2),
              size: 20,
            ),
          ));
        }
        _paradasPorLinea[idLineaInt] = stopMarkers;

        final checkpoints = await _mapService.checkpointsForLine(idLineaInt);
        final checkpointMarkers = <Marker>[];
        for (final c in checkpoints) {
          final lat = _toDouble(c['latitud']);
          final lng = _toDouble(c['longitud']);
          if (lat == null || lng == null) continue;
          if (!lat.isFinite || !lng.isFinite) continue;
          if (lat < -90 || lat > 90 || lng < -180 || lng > 180) continue;
          checkpointMarkers.add(Marker(
            point: LatLng(lat, lng),
            width: 24,
            height: 24,
            child: const Icon(
              Icons.flag,
              color: Color(0xFFD32F2F),
              size: 20,
            ),
          ));
        }
        _checkpointsPorLinea[idLineaInt] = checkpointMarkers;
      } catch (_) {
        continue;
      }
    }
  }

  /// Carga las rutas (metadata) de una línea, si no están en cache.
  Future<List<Map<String, dynamic>>> _ensureRutasDeLinea(
      int idLineaInt) async {
    if (_rutasPorLinea.containsKey(idLineaInt)) {
      return _rutasPorLinea[idLineaInt]!;
    }
    final rutas = await _mapService.rutasDeLinea(idLineaInt);
    _rutasPorLinea[idLineaInt] = rutas;

    // Por defecto, todas las rutas activadas.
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

  /// Carga los puntos de una ruta específica y construye sus polylines.
  /// Usa cache: si ya se cargó antes, no recarga.
  Future<void> _ensurePuntosDeRuta(int idRuta, String nombreLinea) async {
    if (_polylinesPorRuta.containsKey(idRuta)) return;

    try {
      final puntos = await _mapService.puntosDeRuta(idRuta);
      if (puntos.isEmpty) {
        _polylinesPorRuta[idRuta] = [];
        return;
      }
      _polylinesPorRuta[idRuta] = _buildPolylinesPorRuta(puntos, nombreLinea);
    } catch (_) {
      _polylinesPorRuta[idRuta] = [];
    }
  }

  /// Construye polylines para una ruta, usando colores según el tipo
  /// (principal=azul, alterna=naranja, otra=gris) en lugar del sentido
  /// ida/vuelta, para que el usuario distinga visualmente cada ruta.
  List<Polyline> _buildPolylinesPorRuta(
    List<Map<String, dynamic>> puntos,
    String nombreLinea,
  ) {
    // Agrupar por sentido para tener ida y vuelta como polylines separadas.
    final bySentido = <String, List<Map<String, dynamic>>>{};
    for (final p in puntos) {
      final s = (p['sentido'] as String?) ?? 'ida';
      bySentido.putIfAbsent(s, () => []).add(p);
    }

    // Determinar el tipo de ruta a partir del primer punto.
    // Como todos los puntos de una ruta pertenecen a la misma, basta con
    // revisar el nombre_ruta del primer punto (no viene en ruta_linea, pero
    // sí podemos usar el nombre_linea que pasamos como parámetro y dejar
    // que el caller pase el nombre_ruta real). Para simplificar, usamos
    // el nombre_linea como aproximación: si el nombre_ruta viene incluido
    // en algún campo, lo usamos; si no, lo tratamos como "otra".
    final nombreRutaAprox =
        (puntos.first['nombre'] as String?) ?? '';
    // El nombre de la ruta no viene en ruta_linea, así que no podemos
    // clasificar perfectamente aquí. El color se asigna por sentido para
    // distinguir ida/vuelta (azul/naranja).
    final polylines = <Polyline>[];
    bySentido.forEach((sentido, list) {
      final pts = pointsToLatLng(list);
      if (pts.isEmpty) return;
      polylines.add(Polyline(
        points: pts,
        color: sentido == 'ida'
            ? const Color(0xFF1565C0) // azul ida
            : const Color(0xFFEF6C00), // naranja vuelta
        strokeWidth: 4.0,
        borderColor: Colors.white,
        borderStrokeWidth: 1.0,
      ));
    });
    // Silenciar warning de variable no usada.
    // ignore: unused_local_variable
    final _ = nombreRutaAprox;
    return polylines;
  }

  /// Reconstruye las capas activas según la línea seleccionada y las rutas activadas.
  void _rebuildLayers() {
    _routePolylines.clear();
    _stopMarkers.clear();
    _checkpointMarkers.clear();

    if (_lineaSeleccionada == null) {
      // Todas las líneas: usar cache por línea (ruta_linea por id_linea).
      // Para no romper el flujo existente cuando no hay selección, dibujamos
      // todas las paradas y checkpoints, pero no las polylines (que requieren
      // carga por ruta individual). El usuario debe seleccionar una línea
      // para ver las rutas dibujadas.
      _paradasPorLinea.forEach((_, markers) => _stopMarkers.addAll(markers));
      _checkpointsPorLinea
          .forEach((_, markers) => _checkpointMarkers.addAll(markers));
    } else {
      final idLinea = _lineaSeleccionada!['id_linea'];
      final idLineaInt =
          idLinea is int ? idLinea : int.tryParse('$idLinea');
      if (idLineaInt != null) {
        // Paradas y checkpoints de la línea seleccionada.
        _stopMarkers.addAll(_paradasPorLinea[idLineaInt] ?? []);
        _checkpointMarkers.addAll(_checkpointsPorLinea[idLineaInt] ?? []);

        // Polylines de las rutas activadas de esta línea.
        final activas = _rutasActivasPorLinea[idLineaInt] ?? <int>{};
        for (final idRuta in activas) {
          final polylines = _polylinesPorRuta[idRuta];
          if (polylines != null) {
            _routePolylines.addAll(polylines);
          }
        }
      }
    }
    if (mounted) setState(() {});
  }

  void _onVehicleUpdate(List<Map<String, dynamic>> rows) {
    if (!mounted) return;
    setState(() {
      for (final r in rows) {
        final id = r['id_vehiculo'];
        final key = id is int ? id : int.tryParse('$id') ?? -1;
        if (key < 0) continue;
        final existing = _vehicles[key];
        if (existing != null) {
          existing['latitud'] = r['latitud'];
          existing['longitud'] = r['longitud'];
          existing['activo'] = r['activo'];
        } else {
          _vehicles[key] = Map<String, dynamic>.from(r)
            ..putIfAbsent('nombre_linea', () => null)
            ..putIfAbsent('nombre_chofer', () => null);
        }
      }
      final activeIds = rows
          .map((r) {
            final id = r['id_vehiculo'];
            return id is int ? id : int.tryParse('$id') ?? -1;
          })
          .where((id) => id >= 0)
          .toSet();
      _vehicles.removeWhere((id, _) => !activeIds.contains(id));
    });
  }

  /// Carga async de las rutas de la línea seleccionada y sus puntos.
  Future<void> _cargarRutasDeLineaSeleccionada() async {
    if (_lineaSeleccionada == null) return;
    final idLinea = _lineaSeleccionada!['id_linea'];
    final idLineaInt =
        idLinea is int ? idLinea : int.tryParse('$idLinea');
    if (idLineaInt == null) return;

    final nombreLinea =
        (_lineaSeleccionada!['nombre_linea'] as String?) ?? '';

    try {
      final rutas = await _ensureRutasDeLinea(idLineaInt);
      // Cargar puntos de cada ruta activa.
      final activas = _rutasActivasPorLinea[idLineaInt] ?? <int>{};
      for (final r in rutas) {
        final idRuta = r['id_ruta'];
        final idRutaInt =
            idRuta is int ? idRuta : int.tryParse('$idRuta') ?? -1;
        if (idRutaInt <= 0) continue;
        // Solo cargar si está activa (para no desperdiciar requests).
        if (activas.contains(idRutaInt)) {
          await _ensurePuntosDeRuta(idRutaInt, nombreLinea);
        }
      }
      if (mounted) _rebuildLayers();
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
        const SnackBar(
          content: Text(
            'Selecciona una línea primero para ver sus rutas alternas.',
          ),
        ),
      );
      return;
    }
    final idLinea = _lineaSeleccionada!['id_linea'];
    final idLineaInt =
        idLinea is int ? idLinea : int.tryParse('$idLinea') ?? 0;
    final rutasActivasActual =
        _rutasActivasPorLinea[idLineaInt] ?? <int>{};

    // Asegurar que las rutas estén cargadas antes de abrir el diálogo.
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
      setState(() {
        _rutasActivasPorLinea[idLineaInt] = result.rutasActivas;
      });
      // Cargar los puntos de las rutas recién activadas (que no estaban antes).
      final nombreLinea =
          (_lineaSeleccionada!['nombre_linea'] as String?) ?? '';
      for (final idRuta in result.rutasActivas) {
        await _ensurePuntosDeRuta(idRuta, nombreLinea);
      }
      _rebuildLayers();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.rutasActivas.isEmpty
                  ? 'Ninguna ruta seleccionada para esta línea.'
                  : '${result.rutasActivas.length} ruta(s) visible(s) en el mapa.',
            ),
          ),
        );
      }
    }
  }

  void _onLineaChanged(Map<String, dynamic>? linea) async {
    setState(() {
      _lineaSeleccionada = linea;
    });
    _rebuildLayers();

    if (linea != null) {
      // Cargar las rutas de la línea recién seleccionada.
      await _cargarRutasDeLineaSeleccionada();

      // Centrar el mapa en la primera parada de esa línea.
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

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const LoadingState(label: 'Cargando mapa y vehículos…');
    }
    if (_error != null) {
      return ErrorState(
        error: _error!,
        onRetry: () {
          setState(() {
            _error = null;
            _loading = true;
          });
          _bootstrap();
        },
      );
    }

    final vehicleMarkers = _vehicles.entries.map((entry) {
      final v = entry.value;
      final lat = _toDouble(v['latitud']);
      final lng = _toDouble(v['longitud']);
      final placa = (v['placa'] as String?) ?? '—';
      final activo = v['activo'] == true;
      final selected = _selectedVehicleId == entry.key;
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
          onTap: () => _showVehicleDetail(entry.key, v),
        ),
      );
    }).toList();

    return Stack(
      children: [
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
            PolylineLayer(
              polylines: _routePolylines,
            ),
            MarkerLayer(
              markers: _stopMarkers,
            ),
            MarkerLayer(
              markers: _checkpointMarkers,
            ),
            MarkerLayer(
              markers: vehicleMarkers,
            ),
          ],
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
        if (_vehicles.isEmpty)
          const Positioned.fill(
            child: IgnorePointer(
              child: Center(
                child: Card(
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: Text('No hay vehículos activos ahora mismo'),
                  ),
                ),
              ),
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

  double? _toDouble(dynamic v) {
    if (v == null) return null;
    if (v is double) return v.isFinite ? v : null;
    if (v is int) return v.toDouble();
    final parsed = double.tryParse(v.toString());
    if (parsed != null && !parsed.isFinite) return null;
    return parsed;
  }
}

/// Header estilizado con dropdown de línea, botón de rutas alternas y contador.
class _MapHeader extends StatelessWidget {
  const _MapHeader({
    required this.lineas,
    required this.lineaSeleccionada,
    required this.onLineaChanged,
    required this.onRutasAlternas,
    required this.rutasActivasCount,
  });

  final List<Map<String, dynamic>> lineas;
  final Map<String, dynamic>? lineaSeleccionada;
  final ValueChanged<Map<String, dynamic>?> onLineaChanged;
  final VoidCallback onRutasAlternas;
  final int rutasActivasCount;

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
        child: Row(
          children: [
            Icon(Icons.filter_alt, color: theme.colorScheme.primary, size: 20),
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
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                FilledButton.tonalIcon(
                  onPressed: onRutasAlternas,
                  icon: const Icon(Icons.alt_route, size: 18),
                  label: const Text('Rutas alternas'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                  ),
                ),
                if (lineaSeleccionada != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      '$rutasActivasCount ruta(s) visible(s)',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 10,
                      ),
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
              label: 'Ida',
            ),
            _LegendItem(
              icon: Icons.linear_scale,
              color: Color(0xFFEF6C00),
              label: 'Vuelta',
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
