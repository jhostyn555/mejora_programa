import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/lineas_actions.dart';

void main() {
  testWidgets('muestra Crear y Ruta alterna con callbacks separados', (
    tester,
  ) async {
    var crear = 0;
    var alterna = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LineasActions(
            onCrear: () => crear++,
            onCrearRutaAlterna: () => alterna++,
          ),
        ),
      ),
    );

    expect(find.text('Crear'), findsOneWidget);
    expect(find.text('Ruta alterna'), findsOneWidget);

    await tester.tap(find.text('Crear'));
    await tester.tap(find.text('Ruta alterna'));

    expect(crear, 1);
    expect(alterna, 1);
  });
}
