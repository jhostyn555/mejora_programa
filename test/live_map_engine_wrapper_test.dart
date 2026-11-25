import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' as latlng;
import 'package:trufi/live_map/live_map_engine_wrapper.dart';
import 'package:trufi_core_maps/trufi_core_maps.dart';

class _ProveedorFalso extends ProveedorCapaMapaEnVivo {
  @override
  TrufiLayer capa() => const TrufiLayer(id: 'mapa-en-vivo-test');
}

class _EngineFalso extends ITrufiMapEngine {
  List<TrufiLayer>? layersRecibidos;

  @override
  String get id => 'engine-falso';

  @override
  String get name => 'Engine falso';

  @override
  String get description => 'Prueba';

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
    layersRecibidos = layers;
    return const SizedBox.shrink();
  }
}

void main() {
  test('agrega la capa en vivo sin mutar la lista original', () {
    final delegado = _EngineFalso();
    final envoltorio = EnvoltorioMapaEnVivo(
      delegado: delegado,
      proveedorCapa: _ProveedorFalso(),
    );
    final originales = <TrufiLayer>[const TrufiLayer(id: 'route-layer')];

    envoltorio.buildMap(
      initialCamera: const TrufiCameraPosition(
        target: latlng.LatLng(-17.4, -66.2),
        zoom: 14,
      ),
      layers: originales,
    );

    expect(envoltorio.id, 'engine-falso');
    expect(originales.map((c) => c.id), ['route-layer']);
    expect(delegado.layersRecibidos?.map((c) => c.id), [
      'route-layer',
      'mapa-en-vivo-test',
    ]);
  });
}
