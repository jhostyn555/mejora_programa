import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/parada.dart';
import 'package:trufi/admin/ruta_mapa_dialog.dart';
import 'package:trufi/admin/ruta_preview.dart';

class _Harness extends StatelessWidget {
  const _Harness({super.key, required this.preview, required this.homeKey});

  final RutaPreview preview;
  final GlobalKey<_HomeState> homeKey;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: _Home(key: homeKey, preview: preview),
    );
  }
}

class _Home extends StatefulWidget {
  const _Home({super.key, required this.preview});

  final RutaPreview preview;

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  Future<bool?>? resultado;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ElevatedButton(
        onPressed: () {
          resultado = showRutaMapaDialog(
            context: context,
            preview: widget.preview,
            mapaBuilder: (_) => const Placeholder(key: Key('mapa-falso')),
          );
        },
        child: const Text('abrir'),
      ),
    );
  }
}

void main() {
  RutaPreview preview() => construirRutaPreview(
    nombreLinea: 'MiniBus 270',
    origenNombre: 'Plaza Tarija',
    destinoNombre: 'Avenida Pantaleón Dalence',
    latitudOrigen: -17.3734399,
    longitudOrigen: -66.143066,
    latitudDestino: -17.391853,
    longitudDestino: -66.2194095,
    paradas: const [
      ParadaInput(nombre: 'Parada A', latitud: -17.38, longitud: -66.16),
      ParadaInput(nombre: 'Parada B', latitud: -17.39, longitud: -66.20),
    ],
  );

  Future<_HomeState> abrir(WidgetTester tester, {RutaPreview? vista}) async {
    final key = GlobalKey<_HomeState>();
    await tester.pumpWidget(
      _Harness(key: GlobalKey(), preview: vista ?? preview(), homeKey: key),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    return key.currentState!;
  }

  testWidgets('muestra el mapa, la leyenda y las acciones de edición', (
    tester,
  ) async {
    await abrir(tester);

    expect(find.byKey(const Key('mapa-falso')), findsOneWidget);
    expect(find.text('Vista previa del trazado'), findsOneWidget);
    expect(find.textContaining('MiniBus 270'), findsOneWidget);
    expect(find.byKey(const Key('resumen-ruta-distancia')), findsOneWidget);
    expect(find.byKey(const Key('resumen-ruta-paradas')), findsOneWidget);
    expect(find.textContaining('Paradas: 2'), findsOneWidget);
    expect(find.text('Ida'), findsOneWidget);
    expect(find.text('Vuelta (sentido inverso)'), findsOneWidget);
    expect(find.text('Paradas de ida'), findsOneWidget);
    expect(find.text('Destino'), findsOneWidget);
    expect(find.text('Volver a editar'), findsOneWidget);
    expect(find.text('Usar este trazado'), findsOneWidget);
  });

  testWidgets('cabe en una pantalla pequeña', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await abrir(tester);

    expect(find.byKey(const Key('mapa-falso')), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Usar este trazado'), 50);
    await tester.pumpAndSettle();

    expect(find.text('Usar este trazado'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('deshabilita la confirmación con menos de dos coordenadas', (
    tester,
  ) async {
    await abrir(
      tester,
      vista: construirRutaPreview(
        nombreLinea: 'MiniBus 270',
        origenNombre: 'Plaza Tarija',
        destinoNombre: 'Avenida Pantaleón Dalence',
        paradas: const [
          ParadaInput(nombre: 'Parada A', latitud: -17.38, longitud: -66.16),
        ],
      ),
    );

    expect(
      find.text(
        'Se necesitan al menos dos coordenadas válidas para trazar la ruta.',
      ),
      findsOneWidget,
    );
    final botonConfirmar = find.ancestor(
      of: find.text('Usar este trazado'),
      matching: find.byType(FilledButton),
    );
    expect(tester.widget<FilledButton>(botonConfirmar).onPressed, isNull);
  });

  testWidgets('Volver a editar cierra sin confirmar', (tester) async {
    final state = await abrir(tester);

    await tester.tap(find.text('Volver a editar'));
    await tester.pumpAndSettle();

    expect(await state.resultado, isFalse);
  });

  testWidgets('Usar este trazado confirma el mapa', (tester) async {
    final state = await abrir(tester);

    await tester.tap(find.text('Usar este trazado'));
    await tester.pumpAndSettle();

    expect(await state.resultado, isTrue);
  });
}
