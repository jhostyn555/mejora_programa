import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/ubicacion_acciones.dart';

void main() {
  testWidgets('muestra un botón para ubicación actual y otro para mapa', (
    tester,
  ) async {
    final lat = TextEditingController();
    final lng = TextEditingController();
    addTearDown(lat.dispose);
    addTearDown(lng.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UbicacionAcciones(
            etiqueta: 'origen',
            latCtrl: lat,
            lngCtrl: lng,
          ),
        ),
      ),
    );

    expect(find.byTooltip('Usar ubicación actual de origen'), findsOneWidget);
    expect(find.byTooltip('Elegir origen en el mapa'), findsOneWidget);
  });
}
