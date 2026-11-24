import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/linea_dropdown_item.dart';
import 'package:trufi/admin/ruta_alterna_linea_selector.dart';

void main() {
  testWidgets('lista líneas y notifica la línea seleccionada', (tester) async {
    final seleccionadas = <LineaDropdownItem?>[];
    final lineas = [
      LineaDropdownItem(
        idLinea: 117,
        nombreLinea: 'MiniBus 270',
        origenNombre: 'Plaza Tarija',
        destinoNombre: 'Avenida Pantaleón Dalence',
        latitudOrigen: -17.37,
        longitudOrigen: -66.14,
        latitudDestino: -17.39,
        longitudDestino: -66.21,
      ),
      LineaDropdownItem(idLinea: 281, nombreLinea: 'Línea 3'),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Form(
            child: RutaAlternaLineaSelector(
              lineas: lineas,
              onChanged: seleccionadas.add,
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('MiniBus 270').last);
    await tester.pumpAndSettle();

    expect(seleccionadas, hasLength(1));
    expect(seleccionadas.single?.idLinea, 117);
    expect(seleccionadas.single?.origenNombre, 'Plaza Tarija');
  });
}
