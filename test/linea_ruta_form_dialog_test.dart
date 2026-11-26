import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/linea_dropdown_item.dart';
import 'package:trufi/admin/linea_ruta_form_dialog.dart';
import 'package:trufi/admin/parada.dart';
import 'package:trufi/admin/ruta_historial.dart';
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
    bool editarRuta = false,
    String? nombreRuta,
    List<LineaDropdownItem> lineasParaAlterna = const [],
    String nombre = '',
    String origenNombre = '',
    String destinoNombre = '',
    List<ParadaInput> paradasIniciales = const [],
    Completer<Map<String, dynamic>?>? resultadoEscucha,
  }) async {
    final resultado = resultadoEscucha ?? Completer<Map<String, dynamic>?>();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TextButton(
            onPressed: () async {
              final datos = await LineaRutaFormDialog.show(
                context: tester.element(find.byType(TextButton)),
                title: title,
                crearRuta: crearRuta,
                rutaAlterna: rutaAlterna,
                editarRuta: editarRuta,
                nombreRuta: nombreRuta,
                lineasParaAlterna: lineasParaAlterna,
                nombre: nombre,
                origenNombre: origenNombre,
                destinoNombre: destinoNombre,
                paradasIniciales: paradasIniciales,
              );
              if (!resultado.isCompleted) resultado.complete(datos);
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

  testWidgets('editar línea traslada las paradas del programa al guardar', (
    tester,
  ) async {
    final resultado = Completer<Map<String, dynamic>?>();
    await abrirDialogo(
      tester,
      title: 'Editar línea',
      nombre: 'MiniBus 270',
      origenNombre: 'Plaza Tarija',
      destinoNombre: 'Avenida Pantaleón Dalence',
      paradasIniciales: const [
        ParadaInput(nombre: 'Parada A', latitud: -17.38, longitud: -66.16),
      ],
      resultadoEscucha: resultado,
    );

    expect(find.text('Paradas del programa: 1'), findsOneWidget);

    await tester.enterText(campo('Nombre de la parada'), 'Parada Editada');
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();

    final datos = await resultado.future;
    expect(datos, isNotNull);
    final paradas = datos!['paradas'] as List<ParadaInput>;
    expect(paradas.single.nombre, 'Parada Editada');
    expect(paradas.single.latitud, -17.38);
    expect(paradas.single.longitud, -66.16);
  });

  testWidgets('editar ruta devuelve el preview con el nombre indicado', (
    tester,
  ) async {
    final nombreRuta = nombreRutaPrincipal('MiniBus 270');
    final resultado = Completer<Map<String, dynamic>?>();
    await abrirDialogo(
      tester,
      title: 'Editar ruta',
      editarRuta: true,
      nombreRuta: nombreRuta,
      nombre: 'MiniBus 270',
      origenNombre: 'Plaza Tarija',
      destinoNombre: 'Avenida Pantaleón Dalence',
      paradasIniciales: const [
        ParadaInput(nombre: 'Parada A', latitud: -17.38, longitud: -66.16),
      ],
      resultadoEscucha: resultado,
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
    final datos = await resultado.future;

    expect(datos, isNotNull);
    final preview = datos!['ruta'] as RutaPreview;
    expect(preview.nombreRuta, nombreRuta);
    expect(preview.paradas.map((p) => p.nombre).toList(), ['Parada A']);
  });

  testWidgets('editar ruta acepta nombres de hasta 100 caracteres', (
    tester,
  ) async {
    final nombre = 'L' * (maxNombreLineaConRuta + 1);
    final resultado = Completer<Map<String, dynamic>?>();
    await abrirDialogo(
      tester,
      title: 'Editar ruta',
      editarRuta: true,
      nombreRuta: nombreRutaPrincipal(nombre),
      nombre: nombre,
      origenNombre: 'Plaza Tarija',
      destinoNombre: 'Avenida Pantaleón Dalence',
      paradasIniciales: const [
        ParadaInput(nombre: 'Parada A', latitud: -17.38, longitud: -66.16),
      ],
      resultadoEscucha: resultado,
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    expect(resultado.isCompleted, isTrue);
    final datos = resultado.isCompleted ? await resultado.future : null;
    expect(datos, isNotNull);
    expect(
      find.text(
        'El nombre de la línea no puede superar $maxNombreLineaConRuta caracteres',
      ),
      findsNothing,
    );
  });
}
