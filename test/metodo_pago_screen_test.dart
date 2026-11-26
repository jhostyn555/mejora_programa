import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:trufi/cliente/cliente_registro_service.dart';
import 'package:trufi/cliente/metodo_pago_screen.dart';
import 'package:trufi/cliente/pago_datos.dart';
import 'package:trufi/cliente/ruta_pago_datos.dart';
import 'package:trufi/live_map/live_map_state.dart';
import 'package:trufi/live_map/mapa_en_vivo_global.dart';
import 'package:trufi_core_maps/trufi_core_maps.dart';
import 'package:trufi_core_utils/trufi_core_utils.dart';

class _FakeServicio implements ClientePagoDataSource {
  @override
  Future<List<Map<String, dynamic>>> lineasDisponibles() async => const [
    {'id_linea': 7, 'nombre_linea': 'Línea 1'},
  ];

  @override
  Future<RutaPagoDetalle?> rutaDeLinea(int idLinea) async => RutaPagoDetalle(
    nombreLinea: 'Línea 1',
    nombreRuta: 'Línea 1 - Ruta ida/vuelta',
    origen: 'Terminal',
    destino: 'Parque',
    distanciaKm: 3.4,
    distanciaTexto: '3,4 km',
    modo: 'Ida y vuelta',
    paradas: const ['Parada A', 'Parada B'],
    puntosTrazado: const [LatLng(-17.4, -66.2), LatLng(-17.41, -66.21)],
  );

  @override
  Future<void> registrarPago({
    required int idLinea,
    required MetodoPago metodo,
    int? idVehiculo,
    double monto = 0,
  }) async {}
}

class _FakeMapa implements MapaEnVivoPago {
  final ValueNotifier<int> _fotograma = ValueNotifier<int>(0);
  final List<int?> ids = [];

  @override
  ValueListenable<int> get fotograma => _fotograma;

  @override
  EstadoMapaEnVivo get estado => const EstadoMapaEnVivo();

  @override
  Future<void> establecerIdLinea(int? idLinea) async => ids.add(idLinea);

  @override
  void dispose() => _fotograma.dispose();
}

class _FakeUbicacion implements UbicacionPago {
  final List<VoidCallback> _listeners = <VoidCallback>[];

  @override
  LocationResult? get currentLocation => null;

  @override
  Future<LocationPermissionStatus> checkPermission() async =>
      LocationPermissionStatus.serviceDisabled;

  @override
  Future<LocationPermissionStatus> requestPermission() async =>
      LocationPermissionStatus.serviceDisabled;

  @override
  Future<bool> startTracking() async => false;

  @override
  void addListener(VoidCallback listener) => _listeners.add(listener);

  @override
  void removeListener(VoidCallback listener) => _listeners.remove(listener);

  @override
  void dispose() => _listeners.clear();
}

Widget _mapaFalso(
  LatLng centro,
  List<WidgetMarker> marcadores,
  List<TrufiLayer> capas,
) => const SizedBox(key: Key('mapa-pago'));

Future<void> _elegirLinea(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: MetodoPagoScreen(
          mapaEnVivo: _FakeMapa(),
          servicio: _FakeServicio(),
          ubicacion: _FakeUbicacion(),
          constructorMapa: _mapaFalso,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();

  await tester.tap(find.text('Línea 1'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Siguiente'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('muestra ruta trazada con informacion y paradas', (tester) async {
    await _elegirLinea(tester);

    expect(find.byKey(const Key('ruta-pago-resumen')), findsOneWidget);
    expect(find.textContaining('3,4 km'), findsOneWidget);
    expect(find.text('Paradas: 2'), findsOneWidget);
    expect(find.text('Modo: Ida y vuelta'), findsOneWidget);
    expect(find.text('Parada A'), findsOneWidget);
    expect(find.text('Parada B'), findsOneWidget);
    expect(find.byKey(const Key('mapa-pago')), findsOneWidget);
  });

  testWidgets('conserva acceso a vehiculos en vivo desde la ruta', (
    tester,
  ) async {
    await _elegirLinea(tester);

    await tester.tap(find.byKey(const Key('ver-vehiculos-button')));
    await tester.pumpAndSettle();

    expect(find.text('Toca un vehículo para pagar'), findsOneWidget);
  });
}
