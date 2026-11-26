import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:trufi/admin/ruta_picker_mapa.dart';
import 'package:trufi_core_maps/trufi_core_maps.dart';

class _MotorFalso extends ITrufiMapEngine {
  _MotorFalso({this.id = 'motor-falso'});

  @override
  final String id;

  @override
  String get name => 'Motor falso';

  @override
  String get description => 'Motor usado en pruebas';

  List<TrufiLayer>? capasRecibidas;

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
    capasRecibidas = layers;
    return const SizedBox.shrink();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('el envoltorio agrega la capa de ruta sin mutar las capas previas', () {
    final motor = _MotorFalso();
    final capaRuta = TrufiLayer(id: 'ruta-referencia');
    final capaBase = TrufiLayer(id: 'base');
    final envoltorio = EnvoltorioMapaRutaPicker(
      delegado: motor,
      layer: capaRuta,
    );

    envoltorio.buildMap(
      initialCamera: const TrufiCameraPosition(
        target: LatLng(-17.4, -66.2),
        zoom: 14.5,
      ),
      layers: [capaBase],
    );

    expect(motor.capasRecibidas?.map((capa) => capa.id).toList(), [
      'base',
      'ruta-referencia',
    ]);
  });

  test('el manager del picker conserva motores y usa la cámara de la ruta', () {
    final manager = MapEngineManager(
      engines: [
        _MotorFalso(id: 'motor-a'),
        _MotorFalso(id: 'motor-b'),
      ],
      defaultCenter: const LatLng(0, 0),
    );
    final camara = TrufiCameraPosition(
      target: const LatLng(-17.3988, -66.1626),
      zoom: 14.5,
    );

    final resultado = crearManagerMapaPicker(
      manager: manager,
      layer: const TrufiLayer(id: 'ruta-referencia'),
      camera: camara,
    );

    expect(resultado.engines.map((motor) => motor.id).toList(), [
      'motor-a',
      'motor-b',
    ]);
    expect(resultado.currentEngine.id, manager.currentEngine.id);
    expect(resultado.defaultCenter, camara.target);
    expect(resultado.defaultZoom, camara.zoom);
  });
}
