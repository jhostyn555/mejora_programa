import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/linea_dropdown_item.dart';
import 'package:trufi/admin/linea_ruta_form_dialog.dart';
import 'package:trufi/admin/parada.dart';
import 'package:trufi/admin/ruta_preview.dart';

void main() {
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
  ];

  Future<void> abrirDialogo(
    WidgetTester tester, {
    required String title,
    bool crearRuta = false,
    bool rutaAlterna = false,
    List<LineaDropdownItem> lineasParaAlterna = const [],
    String nombre = '',
    String origenNombre = '',
    String destinoNombre = '',
    List<ParadaInput> paradasIniciales = const [],
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TextButton(
            onPressed: () {
              LineaRutaFormDialog.show(
                context: tester.element(find.byType(TextButton)),
                title: title,
                crearRuta: crearRuta,
                rutaAlterna: rutaAlterna,
                lineasParaAlterna: lineasParaAlterna,
                nombre: nombre,
                origenNombre: origenNombre,
                destinoNombre: destinoNombre,
                paradasIniciales: paradasIniciales,
              );
            },
            child: const Text('Abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
  }

  Finder campo(String etiqueta) {
    return find.byWidgetPredicate(
      (widget) =>
          widget is TextField && widget.decoration?.labelText == etiqueta,
    );
  }

  testWidgets('modo alterna oculta el nombre y toma la ubicación de la línea', (
    tester,
  ) async {
    await abrirDialogo(
      tester,
      title: 'Nueva ruta alterna',
      crearRuta: true,
      rutaAlterna: true,
      lineasParaAlterna: lineas,
    );

    expect(campo('Nombre de la ruta (igual a la línea)'), findsNothing);
    expect(
      tester.widget<TextField>(campo('Nombre del punto (Origen)')).readOnly,
      isTrue,
    );
    expect(find.widgetWithText(OutlinedButton, 'Ver mapa'), findsOneWidget);

    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('MiniBus 270').last);
    await tester.pumpAndSettle();

    expect(find.text('MiniBus 270'), findsWidgets);
    expect(
      tester
          .widget<TextField>(campo('Nombre del punto (Origen)'))
          .controller!
          .text,
      'Plaza Tarija',
    );
    final latitudes = tester.widgetList<TextField>(campo('Latitud'));
    expect(latitudes.first.controller!.text, '-17.37');
  });

  testWidgets('editar línea ofrece el botón Ver mapa', (tester) async {
    await abrirDialogo(
      tester,
      title: 'Editar línea',
      nombre: 'MiniBus 270',
      origenNombre: 'Plaza Tarija',
      destinoNombre: 'Avenida Pantaleón Dalence',
    );

    expect(find.widgetWithText(OutlinedButton, 'Ver mapa'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Guardar'), findsOneWidget);
    expect(campo('Nombre de la línea'), findsOneWidget);
  });

  testWidgets('editar línea valida la longitud del nombre al guardar', (
    tester,
  ) async {
    await abrirDialogo(
      tester,
      title: 'Editar línea',
      nombre: ''.padRight(maxNombreLineaConRuta + 1, 'L'),
      origenNombre: 'Plaza Tarija',
      destinoNombre: 'Avenida Pantaleón Dalence',
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'El nombre de la línea no puede superar $maxNombreLineaConRuta caracteres',
      ),
      findsOneWidget,
    );
    expect(find.byType(Dialog), findsOneWidget);
  });

  testWidgets('editar línea muestra todas las paradas iniciales', (
    tester,
  ) async {
    final paradas = List.generate(
      5,
      (i) => ParadaInput(
        nombre: 'Parada ${i + 1}',
        latitud: -17.38 - i / 1000,
        longitud: -66.16 - i / 1000,
      ),
    );

    await abrirDialogo(
      tester,
      title: 'Editar línea',
      nombre: 'MiniBus 270',
      origenNombre: 'Plaza Tarija',
      destinoNombre: 'Avenida Pantaleón Dalence',
      paradasIniciales: paradas,
    );

    for (var numero = 1; numero <= paradas.length; numero++) {
      expect(
        find.byWidgetPredicate(
          (widget) => widget is Text && widget.data == 'Parada $numero',
        ),
        findsOneWidget,
      );
    }
  });
}
