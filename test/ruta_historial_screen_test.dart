import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/ruta_historial.dart';
import 'package:trufi/admin/ruta_historial_screen.dart';
import 'package:trufi/admin/ruta_preview.dart';

class FakeRutaHistorialDataSource implements RutaHistorialDataSource {
  FakeRutaHistorialDataSource({
    required this.lineas,
    required this.rutas,
    Map<int, List<Map<String, dynamic>>>? puntosPorRuta,
  }) : puntosPorRuta = puntosPorRuta ?? {};

  final List<LineaConRutasHistorial> lineas;
  final List<RutaHistorial> rutas;
  final Map<int, List<Map<String, dynamic>>> puntosPorRuta;
  final List<int> actualizaciones = [];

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
  Future<void> updateRutaConPuntos({
    required int idRuta,
    required RutaHistorial ruta,
    required RutaPreview rutaPreview,
  }) async {
    actualizaciones.add(idRuta);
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

  testWidgets('el botón de edición abre el formulario de la ruta principal', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: RutaHistorialScreen(source: source)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Editar principal'));
    await tester.pumpAndSettle();

    expect(find.text('Editar ruta principal'), findsOneWidget);
  });

  testWidgets('el botón de edición abre el formulario de la ruta alterna', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: RutaHistorialScreen(source: source)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Editar alterna'));
    await tester.pumpAndSettle();

    expect(find.text('Editar ruta alterna'), findsOneWidget);
  });

  testWidgets('guardar desde el botón de edición actualiza la ruta principal', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: RutaHistorialScreen(source: source)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Editar principal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(source.actualizaciones, [1]);
    expect(find.text('Ruta actualizada correctamente'), findsOneWidget);
  });

  testWidgets('guardar desde el botón de edición actualiza la ruta alterna', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: RutaHistorialScreen(source: source)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Editar alterna'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(source.actualizaciones, [2]);
    expect(find.text('Ruta actualizada correctamente'), findsOneWidget);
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
