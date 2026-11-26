// lib/control/tabs/control_map_tab.dart
//
// Pestaña principal del mapa de Control: muestra en vivo los vehículos
// activos de las líneas gestionadas, con realtime vía
// TransitService.watchActiveVehicles().

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../utils/map_constants.dart';
import '../widgets/empty_state.dart';
import '../widgets/vehicle_marker.dart';
import '../widgets/vehicle_detail_sheet.dart';
import '../widgets/route_polyline_builder.dart';
import '../services/control_map_service.dart';
import '../../services/transit_service.dart';

/// Pestaña del mapa con vehículos en vivo y rutas de las líneas gestionadas.
class ControlMapTab extends StatefulWidget {
  const ControlMapTab({super.key});

  @override
  State<ControlMapTab> createState() => _ControlMapTabState();
}

class _ControlMapTabState extends State<ControlMapTab> {
  final TransitService _transit = TransitService();
  final ControlMapService _mapService = ControlMapService();
  final MapController _mapController = MapController();

  // Mapa id_vehiculo -> registro completo con nombre_linea/nombre_chofer.
  final Map<int, Map<String, dynamic>> _vehicles = {};

  // Polylines de las rutas de las líneas gestionadas.
  final List<Polyline> _routePolylines = [];

  // Paradas (marcadores azules) y checkpoints (marcadores rojos).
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
      // 1) Cargar líneas gestionadas.
      final lines = await _transit.myManagedLines();
      // 2) Cargar vehículos activos con nombres (RPC active_vehicles).
      final initial = await _transit.activeVehicles();
      // 3) Cargar rutas y paradas para cada línea gestionada.
      await _loadRoutesAndStops(lines);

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
        _loading = false;
      });

      // 4) Suscribirse al stream realtime para actualizar lat/lng.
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

  Future<void> _loadRoutesAndStops(List<Map<String, dynamic>> lines) async {
    _routePolylines.clear();
    _stopMarkers.clear();
    _checkpointMarkers.clear();

    for (final line in lines) {
      final idLinea = line['id_linea'];
      final idLineaInt =
          idLinea is int ? idLinea : int.tryParse('$idLinea');
      if (idLineaInt == null) continue;

      try {
        final points = await _mapService.routePointsForLine(idLineaInt);
        if (points.isNotEmpty) {
          _routePolylines.addAll(buildRoutePolylines(points));
        }
        final stops = await _mapService.stopsForLine(idLineaInt);
        for (final s in stops) {
          final lat = _toDouble(s['latitud']);
          final lng = _toDouble(s['longitud']);
          if (lat == null || lng == null) continue;
          if (!lat.isFinite || !lng.isFinite) continue;
          if (lat < -90 || lat > 90 || lng < -180 || lng > 180) continue;
          _stopMarkers.add(Marker(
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
        final checkpoints = await _mapService.checkpointsForLine(idLineaInt);
        for (final c in checkpoints) {
          final lat = _toDouble(c['latitud']);
          final lng = _toDouble(c['longitud']);
          if (lat == null || lng == null) continue;
          if (!lat.isFinite || !lng.isFinite) continue;
          if (lat < -90 || lat > 90 || lng < -180 || lng > 180) continue;
          _checkpointMarkers.add(Marker(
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
      } catch (_) {
        // Si una línea falla (sin datos, sin permisos), continuamos con la siguiente.
        continue;
      }
    }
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
          // Conservar nombre_linea/nombre_chofer (el stream no los trae).
          existing['latitud'] = r['latitud'];
          existing['longitud'] = r['longitud'];
          existing['activo'] = r['activo'];
        } else {
          // Vehículo nuevo que no estaba en la carga inicial.
          _vehicles[key] = Map<String, dynamic>.from(r)
            ..putIfAbsent('nombre_linea', () => null)
            ..putIfAbsent('nombre_chofer', () => null);
        }
      }
      // Limpiar vehículos que ya no están activos.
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
              label: 'Vehículo activo',
            ),
            _LegendItem(
              icon: Icons.place,
              color: Color(0xFF1976D2),
              label: 'Parada',
            ),
            _LegendItem(
              icon: Icons.flag,
              color: Color(0xFFD32F2F),
              label: 'Punto de control',
            ),
            _LegendItem(
              icon: Icons.linear_scale,
              color: Color(0xFF1565C0),
              label: 'Ruta ida',
            ),
            _LegendItem(
              icon: Icons.linear_scale,
              color: Color(0xFFEF6C00),
              label: 'Ruta vuelta',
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
