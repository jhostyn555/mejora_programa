import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/control/tarifas_linea/tarifa_distancia_campos.dart';
import 'package:trufi/control/tarifas_linea/tarifa_distancia_modelo.dart';

Widget _host({
  required ValueChanged<ConfigTarifaDistancia> onChanged,
  ConfigTarifaDistancia initial = ConfigTarifaDistancia.desactivada,
  GlobalKey<FormState>? formKey,
}) {
  final campos = TarifaDistanciaCampos(initial: initial, onChanged: onChanged);

  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: formKey == null ? campos : Form(key: formKey, child: campos),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('oculta los precios cuando la tarifa está desactivada', (
    tester,
  ) async {
    final cambios = <ConfigTarifaDistancia>[];
    await tester.pumpWidget(_host(onChanged: cambios.add));

    expect(find.byKey(const Key('tarifa-precio-km')), findsNothing);
    expect(find.byKey(const Key('tarifa-precio-ida')), findsNothing);
  });

  testWidgets('al activar muestra el modo base por km y emite cambios', (
    tester,
  ) async {
    final cambios = <ConfigTarifaDistancia>[];
    await tester.pumpWidget(_host(onChanged: cambios.add));

    await tester.tap(find.byKey(const Key('tarifa-por-distancia')));
    await tester.pumpAndSettle();

    expect(cambios.last.porDistancia, isTrue);
    expect(find.byKey(const Key('tarifa-precio-km')), findsOneWidget);
    expect(find.byKey(const Key('tarifa-precio-ida')), findsNothing);

    await tester.enterText(find.byKey(const Key('tarifa-precio-km')), '1,50');
    await tester.pump();

    expect(cambios.last.precioPorKm, 1.5);
  });

  testWidgets('el modo precios por dirección muestra ida y vuelta', (
    tester,
  ) async {
    final cambios = <ConfigTarifaDistancia>[];
    await tester.pumpWidget(_host(onChanged: cambios.add));

    await tester.tap(find.byKey(const Key('tarifa-por-distancia')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tarifa-modo-precios_direccion')));
    await tester.pumpAndSettle();

    expect(cambios.last.modo, ModoTarifaDistancia.preciosDireccion);
    expect(find.byKey(const Key('tarifa-precio-km')), findsNothing);
    expect(find.byKey(const Key('tarifa-precio-ida')), findsOneWidget);
    expect(find.byKey(const Key('tarifa-precio-vuelta')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('tarifa-precio-ida')), '4');
    await tester.enterText(find.byKey(const Key('tarifa-precio-vuelta')), '5');
    await tester.pump();

    expect(cambios.last.precioIda, 4);
    expect(cambios.last.precioVuelta, 5);
  });

  testWidgets('valida el precio por km cuando está activo', (tester) async {
    final formKey = GlobalKey<FormState>();
    await tester.pumpWidget(_host(onChanged: (_) {}, formKey: formKey));

    await tester.tap(find.byKey(const Key('tarifa-por-distancia')));
    await tester.pumpAndSettle();

    expect(formKey.currentState!.validate(), isFalse);
    await tester.pump();
    expect(find.text('Escribe el precio por km'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('tarifa-precio-km')), '1.9.9');
    await tester.pump();
    expect(formKey.currentState!.validate(), isFalse);
    await tester.pump();
    expect(find.text('El precio debe ser un número válido'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('tarifa-precio-km')), '1.25');
    await tester.pump();
    expect(formKey.currentState!.validate(), isTrue);
  });
}
