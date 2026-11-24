import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/parada.dart';
import 'package:trufi/admin/punto_control.dart';
import 'package:trufi/admin/ruta_preview.dart';
import 'package:trufi/admin/ruta_preview_dialog.dart';

void main() {
  testWidgets('muestra la ruta y permite confirmar o editar', (tester) async {
    final preview = construirRutaPreview(
      nombreLinea: 'MiniBus 270',
      origenNombre: 'Plaza Tarija',
      destinoNombre: 'Avenida Pantaleón Dalence',
      paradas: const [
        ParadaInput(nombre: 'Parada A', latitud: -17.38, longitud: -66.16),
      ],
    );
    Future<bool?>? resultado;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () {
                resultado = showRutaPreviewDialog(
                  context: context,
                  preview: preview,
                );
              },
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    expect(find.text('Vista previa de la ruta'), findsOneWidget);
    expect(find.text('Ida'), findsOneWidget);
    expect(find.text('Vuelta'), findsOneWidget);
    expect(find.text('Plaza Tarija'), findsNWidgets(2));
    expect(find.text('Confirmar'), findsOneWidget);
    expect(find.text('Editar'), findsOneWidget);
    expect(find.text('Cancelar'), findsOneWidget);

    await tester.tap(find.text('Confirmar'));
    await tester.pumpAndSettle();

    expect(await resultado, isTrue);
  });

  testWidgets('etiqueta los puntos de control como Control', (tester) async {
    final preview = construirRutaPreview(
      nombreLinea: 'MiniBus 270',
      nombreRuta: 'MiniBus 270',
      origenNombre: 'Plaza Tarija',
      destinoNombre: 'Avenida Pantaleón Dalence',
      paradas: const [
        ParadaInput(nombre: 'Parada A', latitud: -17.38, longitud: -66.16),
      ],
      puntosControl: const [
        PuntoControlInput(
          nombre: 'Control Alterno',
          latitud: -17.385,
          longitud: -66.17,
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () {
                showRutaPreviewDialog(context: context, preview: preview);
              },
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Control ·'), findsNWidgets(2));
  });
}
