import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/ruta_historial.dart';
import 'package:trufi/admin/ruta_historial_screen.dart';
import 'package:trufi/admin/parada.dart';
import 'package:trufi/admin/ruta_preview.dart';

class FakeRutaHistorialDataSource implements RutaHistorialDataSource {
  FakeRutaHistorialDataSource({
    required this.lineas,
    required this.rutas,
    Map<int, List<Map<String, dynamic>>>? puntosPorRuta,
    Map<int, List<ParadaInput>>? paradasPorLinea,
  }) : puntosPorRuta = puntosPorRuta ?? {},
       paradasPorLinea = paradasPorLinea ?? {};

  final List<LineaConRutasHistorial> lineas;
  final List<RutaHistorial> rutas;
  final Map<int, List<Map<String, dynamic>>> puntosPorRuta;
  final Map<int, List<ParadaInput>> paradasPorLinea;
  final List<int> actualizaciones = [];
  final List<RutaPreview> previews = [];

  @override
  Future<List<LineaConRutasHistorial>> getLineasConRutasAlternas() async =>
      lineas;

  @override
  Future<List<RutaHistorial>> getRutasDeLinea({required int idLinea}) async =>
      rutas.where((r) => r.idLinea == idLinea).toList();

  @override
  Future<List<Map<String, dynamic>>> getPuntosRuta(int idRuta) async =>
      puntosPorRuta[idRuta] ?? const [];

  @override
  Future<List<ParadaInput>> getParadasLinea(int idLinea) async =>
      paradasPorLinea[idLinea] ?? const [];

  @override
  Future<void> updateRutaConPuntos({
    required int idRuta,
    required RutaHistorial ruta,
    required RutaPreview rutaPreview,
  }) async {
    actualizaciones.add(idRuta);
    previews.add(rutaPreview);
  }
}

List<Map<String, dynamic>> puntosRutaValidos() => [
  {
    'sentido': 'ida',
    'orden': 1,
    'punto_tipo': 'origen',
    'nombre': 'Plaza Tarija',
    'latitud': -17.37,
    'longitud': -66.14,
  },
  {
    'sentido': 'ida',
    'orden': 2,
    'punto_tipo': 'parada',
    'nombre': 'Parada Central',
    'latitud': -17.38,
    'longitud': -66.18,
  },
  {
    'sentido': 'ida',
    'orden': 3,
    'punto_tipo': 'destino',
    'nombre': 'Avenida Pantaleón Dalence',
    'latitud': -17.39,
    'longitud': -66.21,
  },
];

void main() {
  late FakeRutaHistorialDataSource source;

  setUp(() {
    final nombreLinea = 'Línea 270';
    final principal = RutaHistorial(
      idRuta: 1,
      idLinea: 7,
      nombreRuta: nombreRutaPrincipal(nombreLinea),
      tipo: TipoRutaAdmin.principal,
    );
    final alterna = RutaHistorial(
      idRuta: 2,
      idLinea: 7,
      nombreRuta: nombreLinea,
      tipo: TipoRutaAdmin.alterna,
    );
    source = FakeRutaHistorialDataSource(
      lineas: [
        LineaConRutasHistorial(
          idLinea: 7,
          nombreLinea: nombreLinea,
          origenNombre: 'Plaza Tarija',
          destinoNombre: 'Avenida Pantaleón Dalence',
          latitudOrigen: -17.37,
          longitudOrigen: -66.14,
          latitudDestino: -17.39,
          longitudDestino: -66.21,
          rutas: [principal, alterna],
        ),
      ],
      rutas: [principal, alterna],
      puntosPorRuta: {
        principal.idRuta: puntosRutaValidos(),
        alterna.idRuta: puntosRutaValidos(),
      },
    );
  });

  Future<void> abrirRutaEnDialogo(WidgetTester tester, String textoRuta) async {
    final enDialogo = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text(textoRuta),
    );
    await tester.tap(enDialogo);
    await tester.pumpAndSettle();
  }

  testWidgets('muestra líneas con ruta alterna y abre el selector de rutas', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: RutaHistorialScreen(source: source)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cambiar rutas'), findsOneWidget);
    expect(find.byType(Chip), findsNWidgets(2));

    await tester.tap(find.text('Cambiar rutas'));
    await tester.pumpAndSettle();

    expect(find.text('Rutas de Línea 270'), findsOneWidget);
    expect(find.textContaining('principal'), findsWidgets);
    expect(find.textContaining('alterna'), findsWidgets);
  });

  testWidgets(
    'el botón editar ruta está en la tarjeta y no hay iconos por ruta',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: RutaHistorialScreen(source: source)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Editar ruta'), findsOneWidget);
      expect(find.byTooltip('Editar principal'), findsNothing);
      expect(find.byTooltip('Editar alterna'), findsNothing);
      expect(find.byIcon(Icons.edit), findsNothing);
    },
  );

  testWidgets('editar ruta abre el selector y permite editar una sola opción', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: RutaHistorialScreen(source: source)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Editar ruta'));
    await tester.pumpAndSettle();

    expect(find.text('Rutas de Línea 270'), findsOneWidget);

    await abrirRutaEnDialogo(tester, 'principal: Línea 270 - Ruta ida/vuelta');

    expect(find.text('Editar ruta principal'), findsOneWidget);
  });

  testWidgets('guardar desde editar ruta actualiza solo la ruta principal', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: RutaHistorialScreen(source: source)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Editar ruta'));
    await tester.pumpAndSettle();
    await abrirRutaEnDialogo(tester, 'principal: Línea 270 - Ruta ida/vuelta');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(source.actualizaciones, [1]);
    expect(find.text('Ruta actualizada correctamente'), findsOneWidget);
  });

  testWidgets('guardar desde editar ruta actualiza solo la ruta alterna', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: RutaHistorialScreen(source: source)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Editar ruta'));
    await tester.pumpAndSettle();
    await abrirRutaEnDialogo(tester, 'alterna: Línea 270');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(source.actualizaciones, [2]);
    expect(find.text('Ruta actualizada correctamente'), findsOneWidget);
  });

  testWidgets('editar ruta muestra también las paradas del programa', (
    tester,
  ) async {
    source = FakeRutaHistorialDataSource(
      lineas: source.lineas,
      rutas: source.rutas,
      puntosPorRuta: {2: puntosRutaValidos()},
      paradasPorLinea: {
        7: [
          const ParadaInput(
            nombre: 'Parada Central',
            latitud: -17.38,
            longitud: -66.18,
          ),
          const ParadaInput(
            nombre: 'Parada Norte',
            latitud: -17.381,
            longitud: -66.181,
          ),
        ],
      },
    );

    await tester.pumpWidget(
      MaterialApp(home: RutaHistorialScreen(source: source)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Editar ruta'));
    await tester.pumpAndSettle();
    await abrirRutaEnDialogo(tester, 'alterna: Línea 270');

    expect(find.text('Parada Central'), findsOneWidget);
    expect(find.text('Parada Norte'), findsOneWidget);
    expect(find.text('Paradas del programa: 2'), findsOneWidget);
  });

  testWidgets(
    'guardar sin cambios conserva el trazado al mostrar paradas del programa',
    (tester) async {
      source = FakeRutaHistorialDataSource(
        lineas: source.lineas,
        rutas: source.rutas,
        puntosPorRuta: {1: puntosRutaValidos()},
        paradasPorLinea: {
          7: [
            const ParadaInput(
              nombre: 'Parada Central',
              latitud: -17.38,
              longitud: -66.18,
            ),
            const ParadaInput(
              nombre: 'Parada Norte',
              latitud: -17.381,
              longitud: -66.181,
            ),
          ],
        },
      );

      await tester.pumpWidget(
        MaterialApp(home: RutaHistorialScreen(source: source)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Editar ruta'));
      await tester.pumpAndSettle();
      await abrirRutaEnDialogo(
        tester,
        'principal: Línea 270 - Ruta ida/vuelta',
      );
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(source.actualizaciones, [1]);
      expect(source.previews, hasLength(1));
      expect(source.previews.single.puntosCrudos, hasLength(3));
    },
  );

  testWidgets('editar ruta sin trazado muestra las paradas del programa', (
    tester,
  ) async {
    source = FakeRutaHistorialDataSource(
      lineas: source.lineas,
      rutas: source.rutas,
      puntosPorRuta: {2: const []},
      paradasPorLinea: {
        7: [
          const ParadaInput(
            nombre: 'Parada Central',
            latitud: -17.38,
            longitud: -66.18,
          ),
          const ParadaInput(
            nombre: 'Parada Norte',
            latitud: -17.381,
            longitud: -66.181,
          ),
        ],
      },
    );

    await tester.pumpWidget(
      MaterialApp(home: RutaHistorialScreen(source: source)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Editar ruta'));
    await tester.pumpAndSettle();
    await abrirRutaEnDialogo(tester, 'alterna: Línea 270');

    expect(find.text('Editar ruta alterna'), findsOneWidget);
    expect(find.text('Parada Central'), findsOneWidget);
    expect(find.text('Parada Norte'), findsOneWidget);
  });

  testWidgets('el buscador filtra las líneas por nombre', (tester) async {
    final linea270 = LineaConRutasHistorial(
      idLinea: 7,
      nombreLinea: 'Línea 270',
      rutas: source.lineas.first.rutas,
    );
    final linea130 = LineaConRutasHistorial(
      idLinea: 8,
      nombreLinea: 'Línea 130',
      rutas: const [],
    );
    source = FakeRutaHistorialDataSource(
      lineas: [linea270, linea130],
      rutas: source.rutas,
      puntosPorRuta: source.puntosPorRuta,
    );

    await tester.pumpWidget(
      MaterialApp(home: RutaHistorialScreen(source: source)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Línea 270'), findsOneWidget);
    expect(find.text('Línea 130'), findsOneWidget);
    expect(find.text('2 de 2'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '130');
    await tester.pumpAndSettle();

    expect(find.text('Línea 130'), findsOneWidget);
    expect(find.text('Línea 270'), findsNothing);
    expect(find.text('1 de 2'), findsOneWidget);
  });

  testWidgets('el buscador muestra un mensaje cuando no encuentra líneas', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: RutaHistorialScreen(source: source)),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'inexistente');
    await tester.pumpAndSettle();

    expect(
      find.text('No se encontraron líneas con "inexistente"'),
      findsOneWidget,
    );
  });

  testWidgets('muestra un estado vacío cuando no hay rutas alternas', (
    tester,
  ) async {
    source = FakeRutaHistorialDataSource(lineas: const [], rutas: const []);
    await tester.pumpWidget(
      MaterialApp(home: RutaHistorialScreen(source: source)),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('No hay líneas con ruta alterna registradas.'),
      findsOneWidget,
    );
  });
}
