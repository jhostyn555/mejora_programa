import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:trufi/admin/parada.dart';
import 'package:trufi/admin/ruta_preview.dart';
import 'package:trufi/admin/ubicacion_acciones.dart';
import 'package:trufi_core_maps/trufi_core_maps.dart';

class _MotorFalso extends ITrufiMapEngine {
  @override
  String get id => 'motor-falso';

  @override
  String get name => 'Motor falso';

  @override
  String get description => 'Motor usado en pruebas';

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
    return Column(
      children: [
        for (final capa in layers) SizedBox(key: Key('capa-${capa.id}')),
      ],
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'el picker muestra la ruta de referencia al elegir una ubicación',
    (tester) async {
      final latCtrl = TextEditingController();
      final lngCtrl = TextEditingController();
      final preview = construirRutaPreview(
        nombreLinea: 'Línea 1',
        origenNombre: 'Plaza',
        destinoNombre: ' Coronilla',
        latitudOrigen: -17.39,
        longitudOrigen: -66.15,
        latitudDestino: -17.42,
        longitudDestino: -66.18,
        paradas: const [
          ParadaInput(nombre: 'Central', latitud: -17.4, longitud: -66.16),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ChangeNotifierProvider(
            create: (_) => MapEngineManager(
              engines: [_MotorFalso()],
              defaultCenter: const LatLng(0, 0),
            ),
            child: Scaffold(
              body: UbicacionAcciones(
                etiqueta: 'origen',
                latCtrl: latCtrl,
                lngCtrl: lngCtrl,
                preview: preview,
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byTooltip('Elegir origen en el mapa'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('capa-ruta-preview')), findsOneWidget);
      expect(find.byKey(const Key('resumen-ruta-distancia')), findsOneWidget);
      expect(find.byKey(const Key('resumen-ruta-paradas')), findsOneWidget);
      expect(find.textContaining('Distancia:'), findsOneWidget);
      expect(find.textContaining('Paradas: 1'), findsOneWidget);
    },
  );
}
