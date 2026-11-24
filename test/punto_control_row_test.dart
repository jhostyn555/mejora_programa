import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/punto_control_row.dart';

void main() {
  testWidgets('muestra el numero y los tres campos del punto', (tester) async {
    final nombre = TextEditingController();
    final lat = TextEditingController();
    final lng = TextEditingController();
    addTearDown(() {
      nombre.dispose();
      lat.dispose();
      lng.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PuntoControlRow(
            numero: 2,
            nombreCtrl: nombre,
            latCtrl: lat,
            lngCtrl: lng,
            onRemove: () {},
          ),
        ),
      ),
    );

    expect(find.text('Punto de control 2'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(3));
    expect(find.text('Nombre del punto de control'), findsOneWidget);
    expect(find.text('Latitud'), findsOneWidget);
    expect(find.text('Longitud'), findsOneWidget);
  });

  testWidgets('el boton quitar llama a onRemove', (tester) async {
    final nombre = TextEditingController();
    final lat = TextEditingController();
    final lng = TextEditingController();
    addTearDown(() {
      nombre.dispose();
      lat.dispose();
      lng.dispose();
    });
    var llamadas = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PuntoControlRow(
            numero: 1,
            nombreCtrl: nombre,
            latCtrl: lat,
            lngCtrl: lng,
            onRemove: () => llamadas++,
          ),
        ),
      ),
    );

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pump();

    expect(llamadas, 1);
  });

  testWidgets('el boton quitar se deshabilita cuando es el unico punto', (
    tester,
  ) async {
    final nombre = TextEditingController();
    final lat = TextEditingController();
    final lng = TextEditingController();
    addTearDown(() {
      nombre.dispose();
      lat.dispose();
      lng.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PuntoControlRow(
            numero: 1,
            nombreCtrl: nombre,
            latCtrl: lat,
            lngCtrl: lng,
            onRemove: () => fail('No debería poder eliminarse'),
            puedeEliminar: false,
          ),
        ),
      ),
    );

    final boton = tester.widget<IconButton>(
      find.ancestor(
        of: find.byIcon(Icons.delete_outline),
        matching: find.byType(IconButton),
      ),
    );
    expect(boton.onPressed, isNull);
  });
}
