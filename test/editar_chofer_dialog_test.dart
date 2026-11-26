import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/catalogo_vehiculo.dart';
import 'package:trufi/admin/editar_chofer_datos.dart';
import 'package:trufi/admin/editar_chofer_dialog.dart';

void main() {
  DatosChoferCargados datosValidos() => DatosChoferCargados(
    licencia: '1234567',
    placa: '1234-ABC',
    tipo: 'Trufi',
    descripcion: 'Blanco',
    asientos: '2',
    asientosOcupados: 1,
    idLinea: 1,
    lineas: <Map<String, dynamic>>[
      {'id_linea': 1, 'nombre_linea': 'Línea 1'},
      {'id_linea': 2, 'nombre_linea': 'Línea 2'},
    ],
    catalogo: CatalogoVehiculos(
      tipos: const [
        TipoVehiculoCatalogo(id: 1, nombre: 'Trufi', activo: true),
        TipoVehiculoCatalogo(id: 2, nombre: 'Micro', activo: true),
      ],
      marcas: const [
        MarcaVehiculoCatalogo(
          id: 10,
          idTipo: 1,
          nombre: 'Toyota',
          activo: true,
        ),
        MarcaVehiculoCatalogo(
          id: 20,
          idTipo: 1,
          nombre: 'Nissan',
          activo: true,
        ),
      ],
      modelos: const [
        ModeloVehiculoCatalogo(
          id: 100,
          idTipo: 1,
          idMarca: 10,
          nombre: 'Corolla',
          activo: true,
        ),
        ModeloVehiculoCatalogo(
          id: 200,
          idTipo: 1,
          idMarca: 20,
          nombre: 'Sentra',
          activo: true,
        ),
      ],
    ),
    idTipoCatalogo: 1,
    idMarcaCatalogo: 10,
    idModeloCatalogo: 100,
  );

  Future<void> abrirDialogo(
    WidgetTester tester, {
    required CargarDatosChoferAdmin cargarDatos,
    required Future<void> Function(DatosChoferFormulario datos) guardarDatos,
    void Function(bool? resultado)? onResult,
    Future<bool> Function(int idLinea)? cargarVisibilidadMapa,
    Future<void> Function(int idLinea, bool visible)? guardarVisibilidadMapa,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                final resultado = await showEditarChoferDialog(
                  context: context,
                  nombreUsuario: 'Chofer Demo',
                  cargarDatos: cargarDatos,
                  guardarDatos: guardarDatos,
                  cargarVisibilidadMapa: cargarVisibilidadMapa,
                  guardarVisibilidadMapa: guardarVisibilidadMapa,
                );
                onResult?.call(resultado);
              },
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
  }

  Future<void> tocar(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('muestra y precarga los seis campos', (tester) async {
    await abrirDialogo(
      tester,
      cargarDatos: () async => datosValidos(),
      guardarDatos: (_) async {},
    );

    expect(find.byKey(const Key('editar-chofer-dialog')), findsOneWidget);
    expect(find.byKey(const Key('editar-chofer-licencia')), findsOneWidget);
    expect(find.byKey(const Key('editar-chofer-placa')), findsOneWidget);
    expect(find.byKey(const Key('editar-chofer-tipo')), findsOneWidget);
    expect(find.byKey(const Key('editar-chofer-linea')), findsOneWidget);
    expect(find.byKey(const Key('editar-chofer-descripcion')), findsOneWidget);
    expect(find.byKey(const Key('editar-chofer-asientos')), findsOneWidget);

    expect(
      tester
          .widget<TextFormField>(
            find.byKey(const Key('editar-chofer-licencia')),
          )
          .controller!
          .text,
      '1234567',
    );
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('editar-chofer-placa')))
          .controller!
          .text,
      '1234-ABC',
    );
    expect(find.text('Trufi'), findsWidgets);
    expect(find.text('Línea 1'), findsWidgets);
    expect(
      tester
          .widget<TextFormField>(
            find.byKey(const Key('editar-chofer-asientos')),
          )
          .controller!
          .text,
      '2',
    );
  });

  testWidgets('no guarda con licencia placeholder ni placa vacía', (
    tester,
  ) async {
    final guardados = <DatosChoferFormulario>[];
    await abrirDialogo(
      tester,
      cargarDatos: () async =>
          datosValidos().copyWith(licencia: 'AUTO-1234', placa: ''),
      guardarDatos: (datos) async {
        guardados.add(datos);
      },
    );

    await tocar(tester, find.byKey(const Key('editar-chofer-guardar')));

    expect(guardados, isEmpty);
    expect(find.text('Escribe la licencia real'), findsOneWidget);
    expect(find.text('Escribe la placa'), findsOneWidget);
  });

  testWidgets('no guarda con capacidad menor que la ocupación', (tester) async {
    var guardo = false;
    await abrirDialogo(
      tester,
      cargarDatos: () async =>
          datosValidos().copyWith(asientos: '1', asientosOcupados: 2),
      guardarDatos: (_) async {
        guardo = true;
      },
    );

    await tocar(tester, find.byKey(const Key('editar-chofer-guardar')));

    expect(
      find.text('Hay más pasajeros que la capacidad indicada'),
      findsOneWidget,
    );
    expect(guardo, isFalse);
  });

  testWidgets('guarda datos normalizados y cierra con éxito', (tester) async {
    DatosChoferFormulario? guardado;
    bool? resultado;
    await abrirDialogo(
      tester,
      cargarDatos: () async => datosValidos(),
      guardarDatos: (datos) async {
        guardado = datos;
      },
      onResult: (value) => resultado = value,
    );

    await tester.enterText(
      find.byKey(const Key('editar-chofer-licencia')),
      ' 7654321 ',
    );
    await tester.enterText(
      find.byKey(const Key('editar-chofer-placa')),
      ' ab-999 ',
    );
    await tester.enterText(
      find.byKey(const Key('editar-chofer-descripcion')),
      ' Azul ',
    );
    await tester.enterText(
      find.byKey(const Key('editar-chofer-asientos')),
      ' 5 ',
    );

    await tocar(tester, find.byKey(const Key('editar-chofer-tipo')));
    await tocar(tester, find.text('Micro').last);

    await tocar(tester, find.byKey(const Key('editar-chofer-linea')));
    await tocar(tester, find.text('Línea 2').last);

    await tocar(tester, find.byKey(const Key('editar-chofer-guardar')));

    expect(guardado, isNotNull);
    expect(guardado!.licencia, '7654321');
    expect(guardado!.placa, 'AB-999');
    expect(guardado!.tipo, 'Micro');
    expect(guardado!.descripcion, 'Azul');
    expect(guardado!.asientos, 5);
    expect(guardado!.idLinea, 2);
    expect(resultado, isTrue);
  });

  testWidgets('guarda los ids del catalogo precargados', (tester) async {
    DatosChoferFormulario? guardado;
    await abrirDialogo(
      tester,
      cargarDatos: () async => datosValidos(),
      guardarDatos: (datos) async => guardado = datos,
    );

    await tocar(tester, find.byKey(const Key('editar-chofer-guardar')));

    expect(guardado, isNotNull);
    expect(guardado!.idTipo, 1);
    expect(guardado!.idMarca, 10);
    expect(guardado!.idModelo, 100);
  });

  testWidgets('muestra error de carga y permite reintentar', (tester) async {
    var intentos = 0;
    await abrirDialogo(
      tester,
      cargarDatos: () async {
        intentos++;
        if (intentos == 1) {
          throw StateError('El usuario aún no tiene registro de chofer.');
        }
        return datosValidos();
      },
      guardarDatos: (_) async {},
    );

    expect(
      find.text('El usuario aún no tiene registro de chofer.'),
      findsOneWidget,
    );
    expect(find.text('Reintentar'), findsOneWidget);

    await tocar(tester, find.text('Reintentar'));

    expect(find.byKey(const Key('editar-chofer-licencia')), findsOneWidget);
    expect(
      find.text('El usuario aún no tiene registro de chofer.'),
      findsNothing,
    );
  });

  testWidgets('un error al guardar mantiene el diálogo abierto', (
    tester,
  ) async {
    var intentos = 0;
    await abrirDialogo(
      tester,
      cargarDatos: () async => datosValidos(),
      guardarDatos: (_) async {
        intentos++;
        throw StateError('El chofer no tiene vehículo activo');
      },
    );

    await tocar(tester, find.byKey(const Key('editar-chofer-guardar')));

    expect(find.text('El chofer no tiene vehículo activo.'), findsOneWidget);
    expect(find.byKey(const Key('editar-chofer-dialog')), findsOneWidget);

    await tocar(tester, find.byKey(const Key('editar-chofer-guardar')));
    expect(intentos, 2);
  });

  testWidgets('permite hacer visible al chofer desde Usuarios', (tester) async {
    final visibilidadGuardada = <Map<String, dynamic>>[];
    await abrirDialogo(
      tester,
      cargarDatos: () async => datosValidos(),
      guardarDatos: (_) async {},
      cargarVisibilidadMapa: (idLinea) async {
        expect(idLinea, 1);
        return false;
      },
      guardarVisibilidadMapa: (idLinea, visible) async {
        visibilidadGuardada.add({'idLinea': idLinea, 'visible': visible});
      },
    );

    final interruptor = find.byKey(const Key('editar-chofer-visible-mapa'));
    expect(interruptor, findsOneWidget);
    expect(tester.widget<SwitchListTile>(interruptor).value, isFalse);

    await tocar(tester, interruptor);
    expect(tester.widget<SwitchListTile>(interruptor).value, isTrue);

    await tocar(tester, find.byKey(const Key('editar-chofer-guardar')));
    expect(visibilidadGuardada, [
      {'idLinea': 1, 'visible': true},
    ]);
  });
}
