import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/historial_cambio_rol.dart';
import 'package:trufi/admin/historial_cambio_rol_list.dart';

void main() {
  testWidgets('muestra cambios de rol con nombres, fecha y detalle', (
    tester,
  ) async {
    final cambio = CambioRolHistorial(
      id: 1,
      idUsuario: 'user-1',
      idActor: 'admin-1',
      rolAnterior: 'chofer',
      rolNuevo: 'cliente',
      detalle: 'Rol anterior: chofer | licencia L-1',
      motivo: 'baja del chofer',
      fecha: DateTime.utc(2026, 11, 25, 10, 30),
      nombreUsuario: 'Juan Pérez',
      nombreActor: 'María Admin',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HistorialCambioRolList(cambios: Future.value([cambio])),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cambios de rol'), findsOneWidget);
    expect(find.text('Chofer → Cliente'), findsOneWidget);
    expect(find.textContaining('Juan Pérez'), findsOneWidget);
    expect(find.textContaining('25/11/2026'), findsOneWidget);
    expect(find.textContaining('María Admin'), findsOneWidget);
    expect(find.textContaining('baja del chofer'), findsOneWidget);
    expect(
      find.textContaining('Rol anterior: chofer | licencia L-1'),
      findsOneWidget,
    );
  });

  testWidgets('muestra estado vacío', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: HistorialCambioRolList(cambios: null)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No hay cambios de rol registrados'), findsOneWidget);
  });
}
