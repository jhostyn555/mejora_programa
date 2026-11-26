import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:trufi_core_maps/trufi_core_maps.dart';

class EnvoltorioMapaRutaPicker extends ITrufiMapEngine {
  EnvoltorioMapaRutaPicker({required this.delegado, required this.layer});

  final ITrufiMapEngine delegado;
  final TrufiLayer layer;

  @override
  String get id => delegado.id;

  @override
  String get name => delegado.name;

  @override
  String get description => delegado.description;

  @override
  Widget? get previewWidget => delegado.previewWidget;

  @override
  String localizedName(BuildContext context) => delegado.localizedName(context);

  @override
  String localizedDescription(BuildContext context) =>
      delegado.localizedDescription(context);

  @override
  Future<void> initialize() => delegado.initialize();

  @override
  Widget buildMap({
    TrufiMapController? controller,
    required TrufiCameraPosition initialCamera,
    TrufiCameraPosition? camera,
    ValueChanged<TrufiCameraPosition>? onCameraChanged,
    void Function(LatLng)? onMapClick,
    void Function(LatLng)? onMapLongClick,
    List<TrufiLayer> layers = const [],
    List<WidgetMarker> widgetMarkers = const [],
  }) {
    return delegado.buildMap(
      controller: controller,
      initialCamera: initialCamera,
      camera: camera,
      onCameraChanged: onCameraChanged,
      onMapClick: onMapClick,
      onMapLongClick: onMapLongClick,
      layers: [...layers, layer],
      widgetMarkers: widgetMarkers,
    );
  }
}

MapEngineManager crearManagerMapaPicker({
  required MapEngineManager manager,
  required TrufiLayer layer,
  required TrufiCameraPosition camera,
}) {
  return MapEngineManager(
    engines: [
      for (final motor in manager.engines)
        EnvoltorioMapaRutaPicker(delegado: motor, layer: layer),
    ],
    defaultCenter: camera.target,
    defaultZoom: camera.zoom,
    defaultIndex: manager.currentIndex,
  );
}
