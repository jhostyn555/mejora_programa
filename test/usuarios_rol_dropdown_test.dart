import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/usuarios_linea_dropdown.dart';
import 'package:trufi/admin/usuarios_rol_dropdown.dart';
import 'package:trufi/auth/auth_service.dart';

void main() {
  testWidgets('muestra Todos los roles y notifica el rol elegido', (
    tester,
  ) async {
    final seleccionados = <AppRole?>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UsuariosRolDropdown(value: null, onChanged: seleccionados.add),
        ),
      ),
    );

    expect(find.text('Todos los roles'), findsOneWidget);
    expect(find.byIcon(Icons.people_outline), findsOneWidget);

    await tester.tap(find.byType(DropdownButton<AppRole>));
    await tester.pumpAndSettle();
    expect(find.text('Todos los roles'), findsNWidgets(2));

    await tester.tap(find.text('Chofer').last);
    await tester.pumpAndSettle();

    expect(seleccionados, <AppRole?>[AppRole.chofer]);
  });

  testWidgets('los filtros de rol y línea caben en pantalla estrecha', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Wrap(
            children: [
              UsuariosRolDropdown(value: null, onChanged: (_) {}),
              UsuariosLineaDropdown(
                value: 11,
                lineas: [
                  {
                    'id_linea': 11,
                    'nombre_linea':
                        'Línea 11 con un nombre muy largo para forzar desbordamiento',
                  },
                ],
                onChanged: (_) {},
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.byType(UsuariosRolDropdown), findsOneWidget);
    expect(find.byType(UsuariosLineaDropdown), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('permite volver a Todos los roles', (tester) async {
    final seleccionados = <AppRole?>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UsuariosRolDropdown(
            value: AppRole.control,
            onChanged: seleccionados.add,
          ),
        ),
      ),
    );

    expect(find.text('Control'), findsOneWidget);

    await tester.tap(find.byType(DropdownButton<AppRole>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Todos los roles').last);
    await tester.pumpAndSettle();

    expect(seleccionados, <AppRole?>[null]);
  });
}
