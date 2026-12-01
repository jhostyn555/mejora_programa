import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:trufi/cliente/cliente_registro_service.dart';
import 'package:trufi/cliente/metodo_pago_screen.dart';
import 'package:trufi/cliente/pago_datos.dart';
import 'package:trufi/cliente/ruta_pago_datos.dart';
import 'package:trufi/cliente/tarifa_pago_datos.dart';
import 'package:trufi/control/tarifas_linea/tarifa_distancia_modelo.dart';
import 'package:trufi/live_map/live_map_state.dart';
import 'package:trufi/live_map/mapa_en_vivo_global.dart';
import 'package:trufi_core_maps/trufi_core_maps.dart';
import 'package:trufi_core_utils/trufi_core_utils.dart';

class _FakeServicio implements ClientePagoDataSource {
  _FakeServicio({this.sinTarifa = false});

  final bool sinTarifa;
  bool? ultimaEsVuelta;
  int? ultimoIdVehiculo;
  double? ultimoMonto;

  @override
  Future<List<Map<String, dynamic>>> lineasDisponibles() async => const [
    {'id_linea': 7, 'nombre_linea': 'Línea 1'},
  ];

  @override
  Future<RutaPagoDetalle?> rutaDeLinea(
    int idLinea, {
    bool esVuelta = false,
  }) async {
    ultimaEsVuelta = esVuelta;
    return RutaPagoDetalle(
      nombreLinea: 'Línea 1',
      nombreRuta: 'Línea 1 - Ruta ida/vuelta',
      origen: 'Terminal',
      destino: 'Parque',
      distanciaKm: 3.4,
      distanciaTexto: '3,4 km',
      modo: 'Ida y vuelta',
      paradas: const ['Parada A', 'Parada B'],
      puntosTrazado: const [LatLng(-17.4, -66.2), LatLng(-17.41, -66.21)],
      tarifa: sinTarifa
          ? null
          : TarifaViaje(
              tipo: 'Normal',
              monto: esVuelta ? 7 : 6,
              base: 6,
              config: const ConfigTarifaDistancia(
                porDistancia: true,
                modo: ModoTarifaDistancia.preciosDireccion,
                precioIda: 6,
                precioVuelta: 7,
              ),
              distanciaKm: 3.4,
              esVuelta: esVuelta,
              configuracionLinea: true,
              personalizada: false,
            ),
    );
  }

  @override
  Future<void> registrarPago({
    required int idLinea,
    required MetodoPago metodo,
    int? idVehiculo,
    double monto = 0,
  }) async {
    ultimoIdVehiculo = idVehiculo;
    ultimoMonto = monto;
  }
}

class _FakeMapa implements MapaEnVivoPago {
  _FakeMapa({this.estado = const EstadoMapaEnVivo()});

  final ValueNotifier<int> _fotograma = ValueNotifier<int>(0);
  final List<int?> ids = [];

  @override
  final EstadoMapaEnVivo estado;

  @override
  ValueListenable<int> get fotograma => _fotograma;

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
) => SingleChildScrollView(
  key: const Key('mapa-pago'),
  child: Column(
    children: [
      for (final marcador in marcadores)
        SizedBox(
          width: marcador.size.width,
          height: marcador.size.height,
          child: marcador.child,
        ),
    ],
  ),
);

Future<_FakeServicio> _elegirLinea(
  WidgetTester tester, {
  _FakeServicio? servicio,
  _FakeMapa? mapa,
}) async {
  final fake = servicio ?? _FakeServicio();
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: MetodoPagoScreen(
          mapaEnVivo: mapa ?? _FakeMapa(),
          servicio: fake,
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
  return fake;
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
    expect(find.byKey(const Key('ruta-pago-tarifa')), findsOneWidget);
    expect(find.text('Bs. 6.00'), findsOneWidget);
    expect(find.byKey(const Key('ruta-pago-tarifa-direccion')), findsOneWidget);
  });

  testWidgets('cambia entre ida y vuelta y recalcula la tarifa', (
    tester,
  ) async {
    final servicio = await _elegirLinea(tester);

    expect(find.text('Bs. 6.00'), findsOneWidget);

    await tester.tap(find.byKey(const Key('ruta-pago-tarifa-vuelta')));
    await tester.pumpAndSettle();

    expect(servicio.ultimaEsVuelta, isTrue);
    expect(find.text('Bs. 7.00'), findsOneWidget);
    expect(find.textContaining('Vuelta · Bs. 7.00'), findsOneWidget);
  });

  testWidgets('registra el pago con el monto calculado', (tester) async {
    final servicio = _FakeServicio();
    final mapa = _FakeMapa(
      estado: EstadoMapaEnVivo(
        vehiculos: [
          VehiculoEnVivo(
            idVehiculo: 42,
            idLinea: 7,
            posicion: const LatLng(-17.4, -66.2),
            actualizadoEn: DateTime(2026, 1, 1),
            activo: true,
            ubicacionActiva: true,
          ),
        ],
      ),
    );
    await _elegirLinea(tester, servicio: servicio, mapa: mapa);

    await tester.ensureVisible(find.byKey(const Key('ver-vehiculos-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ver-vehiculos-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pagar-vehiculo-42')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('pago-total')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('pago-total')),
        matching: find.text('Bs. 6.00'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Confirmar pago'));
    await tester.pumpAndSettle();

    expect(servicio.ultimoIdVehiculo, 42);
    expect(servicio.ultimoMonto, 6);
  });

  testWidgets('no permite confirmar el pago sin tarifa configurada', (
    tester,
  ) async {
    final servicio = _FakeServicio(sinTarifa: true);
    final mapa = _FakeMapa(
      estado: EstadoMapaEnVivo(
        vehiculos: [
          VehiculoEnVivo(
            idVehiculo: 42,
            idLinea: 7,
            posicion: const LatLng(-17.4, -66.2),
            actualizadoEn: DateTime(2026, 1, 1),
            activo: true,
            ubicacionActiva: true,
          ),
        ],
      ),
    );
    await _elegirLinea(tester, servicio: servicio, mapa: mapa);

    await tester.ensureVisible(find.byKey(const Key('ver-vehiculos-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ver-vehiculos-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pagar-vehiculo-42')));
    await tester.pumpAndSettle();

    final confirmar = tester.widget<FilledButton>(
      find.byKey(const Key('pago-confirmar')),
    );
    expect(confirmar.onPressed, isNull);
    expect(find.byKey(const Key('pago-sin-tarifa')), findsOneWidget);

    await tester.tap(find.byKey(const Key('pago-confirmar')));
    await tester.pumpAndSettle();

    expect(servicio.ultimoIdVehiculo, isNull);
    expect(servicio.ultimoMonto, isNull);
  });

  testWidgets('conserva acceso a vehiculos en vivo desde la ruta', (
    tester,
  ) async {
    await _elegirLinea(tester);

    await tester.ensureVisible(find.byKey(const Key('ver-vehiculos-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ver-vehiculos-button')));
    await tester.pumpAndSettle();

    expect(find.text('Toca un vehículo para pagar'), findsOneWidget);
  });
}
