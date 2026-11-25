import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/usuarios_linea_dropdown.dart';

void main() {
  List<Map<String, dynamic>> lineasDePrueba() => [
    {'id_linea': 11, 'nombre_linea': 'Línea 11'},
    {'id_linea': 22, 'nombre_linea': 'Línea 22'},
  ];

  testWidgets('muestra Todas las líneas y notifica la línea elegida', (
    tester,
  ) async {
    final seleccionadas = <int?>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UsuariosLineaDropdown(
            value: null,
            lineas: lineasDePrueba(),
            onChanged: seleccionadas.add,
          ),
        ),
      ),
    );

    expect(find.text('Todas las líneas'), findsOneWidget);
    expect(find.byIcon(Icons.filter_list), findsOneWidget);

    await tester.tap(find.byType(DropdownButton<int>));
    await tester.pumpAndSettle();
    expect(find.text('Todas las líneas'), findsNWidgets(2));

    await tester.tap(find.text('Línea 22').last);
    await tester.pumpAndSettle();

    expect(seleccionadas, <int?>[22]);
  });

  testWidgets('permite volver a Todas las líneas', (tester) async {
    final seleccionadas = <int?>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UsuariosLineaDropdown(
            value: 11,
            lineas: lineasDePrueba(),
            onChanged: seleccionadas.add,
          ),
        ),
      ),
    );

    expect(find.text('Línea 11'), findsOneWidget);

    await tester.tap(find.byType(DropdownButton<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Todas las líneas').last);
    await tester.pumpAndSettle();

    expect(seleccionadas, <int?>[null]);
  });

  testWidgets('ignora filas de línea sin id', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UsuariosLineaDropdown(
            value: null,
            lineas: [
              {'id_linea': null, 'nombre_linea': 'Línea inválida'},
              {'id_linea': 11, 'nombre_linea': 'Línea 11'},
            ],
            onChanged: (_) {},
          ),
        ),
      ),
    );

    await tester.tap(find.byType(DropdownButton<int>));
    await tester.pumpAndSettle();

    expect(find.text('Línea inválida'), findsNothing);
    expect(find.text('Línea 11'), findsOneWidget);
  });
}
