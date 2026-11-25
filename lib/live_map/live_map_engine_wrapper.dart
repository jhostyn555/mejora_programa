import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' as latlng;
import 'package:trufi_core_maps/trufi_core_maps.dart';

abstract class ProveedorCapaMapaEnVivo {
  TrufiLayer capa();

  ValueListenable<int>? get fotograma => null;
}

class EnvoltorioMapaEnVivoOffline extends EnvoltorioMapaEnVivo {
  EnvoltorioMapaEnVivoOffline({
    required super.delegado,
    required super.proveedorCapa,
  });
}

class EnvoltorioMapaEnVivo extends ITrufiMapEngine {
  EnvoltorioMapaEnVivo({required this.delegado, required this.proveedorCapa});

  final ITrufiMapEngine delegado;
  final ProveedorCapaMapaEnVivo proveedorCapa;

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
    void Function(latlng.LatLng)? onMapClick,
    void Function(latlng.LatLng)? onMapLongClick,
    List<TrufiLayer> layers = const [],
    List<WidgetMarker> widgetMarkers = const [],
  }) {
    Widget construir() => delegado.buildMap(
      controller: controller,
      initialCamera: initialCamera,
      camera: camera,
      onCameraChanged: onCameraChanged,
      onMapClick: onMapClick,
      onMapLongClick: onMapLongClick,
      layers: [...layers, proveedorCapa.capa()],
      widgetMarkers: widgetMarkers,
    );

    final fotograma = proveedorCapa.fotograma;
    if (fotograma == null) return construir();
    return ValueListenableBuilder<int>(
      valueListenable: fotograma,
      builder: (context, value, child) => construir(),
    );
  }
}
