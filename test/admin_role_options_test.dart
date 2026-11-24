import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/admin_dashboard.dart';
import 'package:trufi/auth/auth_service.dart';

void main() {
  group('rolesAsignablesPorAdmin', () {
    test('excluye el rol administrador', () {
      expect(rolesAsignablesPorAdmin, isNot(contains(AppRole.admin)));
    });

    test('mantiene cliente, chofer y control', () {
      expect(rolesAsignablesPorAdmin, [
        AppRole.cliente,
        AppRole.chofer,
        AppRole.control,
      ]);
    });
  });

  group('valorInicialRolParaCambio', () {
    test('usa el rol actual cuando es asignable', () {
      expect(valorInicialRolParaCambio(AppRole.control), AppRole.control);
    });

    test('no selecciona el rol administrador', () {
      expect(valorInicialRolParaCambio(AppRole.admin), isNull);
    });
  });

  testWidgets('el dropdown de Cambiar rol no ofrece Administrador', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CambiarRolDropdown(
            currentRole: AppRole.cliente,
            onChanged: (_) {},
          ),
        ),
      ),
    );
    final dropdown = tester.widget<DropdownButton<AppRole>>(
      find.byType(DropdownButton<AppRole>),
    );
    expect(dropdown.items!.map((item) => item.value), [
      AppRole.cliente,
      AppRole.chofer,
      AppRole.control,
    ]);
    expect(dropdown.value, AppRole.cliente);

    await tester.tap(find.byType(DropdownButton<AppRole>));
    await tester.pumpAndSettle();

    expect(find.text('Administrador'), findsNothing);
  });
}
