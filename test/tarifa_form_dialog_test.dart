import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/control/tarifas_linea/tarifa_linea_form_dialog.dart';
import 'package:trufi/control/tarifas_linea/tarifa_linea_modelo.dart';

const _tarifasGlobales = [
  TarifaGlobal(
    id: 1,
    tipo: 'normal',
    monto: 2.5,
    descripcion: 'General',
    activo: true,
  ),
  TarifaGlobal(
    id: 2,
    tipo: 'estudiante',
    monto: 1.5,
    descripcion: '',
    activo: true,
  ),
];

const _linea = LineaTarifa(id: 10, nombre: 'Línea 10', descripcion: '');

Future<void> abrirFormulario(
  WidgetTester tester,
  void Function(TarifaLineaFormResultado? resultado) onResultado,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () async {
              onResultado(
                await showTarifaLineaFormDialog(
                  context: context,
                  linea: _linea,
                  tarifasGlobales: _tarifasGlobales,
                  efectivas: combinarTarifasPorLinea(
                    globales: _tarifasGlobales,
                    overrides: const [],
                    idLinea: _linea.id,
                  ),
                ),
              );
            },
            child: const Text('Abrir tarifa'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Abrir tarifa'));
  await tester.pumpAndSettle();
}

TextFormField campo(WidgetTester tester, String key) =>
    tester.widget<TextFormField>(find.byKey(Key(key)));

void main() {
  testWidgets('muestra un campo por tarifa y el monto global', (tester) async {
    await abrirFormulario(tester, (_) {});

    expect(find.byKey(const Key('tarifa-linea-form-constrained')), findsOneWidget);
    expect(find.byKey(const Key('tarifa-linea-monto-normal')), findsOneWidget);
    expect(
      find.byKey(const Key('tarifa-linea-monto-estudiante')),
      findsOneWidget,
    );
    expect(find.textContaining('Global: Bs. 2.50'), findsOneWidget);
    expect(find.text('Cancelar'), findsOneWidget);
    expect(find.text('Guardar'), findsOneWidget);
  });

  testWidgets('valida montos inválidos con mensajes exactos', (tester) async {
    await abrirFormulario(tester, (_) {});

    final campoMonto = campo(tester, 'tarifa-linea-monto-normal');
    expect(campoMonto.validator?.call(''), 'Escribe el monto');
    expect(campoMonto.validator?.call('abc'), 'El monto debe ser un número válido');
    expect(campoMonto.validator?.call('-1'), 'El monto no puede ser negativo');
    expect(
      campoMonto.validator?.call('1.234'),
      'El monto debe tener máximo 2 decimales',
    );
    expect(campoMonto.validator?.call('3,50'), isNull);
  });

  testWidgets('devuelve solo los cambios respecto a la tarifa global', (
    tester,
  ) async {
    TarifaLineaFormResultado? resultado;
    await abrirFormulario(tester, (r) => resultado = r);

    await tester.enterText(
      find.byKey(const Key('tarifa-linea-monto-normal')),
      '4,25',
    );
    await tester.enterText(
      find.byKey(const Key('tarifa-linea-monto-estudiante')),
      '1.50',
    );
    await tester.tap(find.byKey(const Key('tarifa-linea-guardar')));
    await tester.pumpAndSettle();

    expect(resultado, isNotNull);
    expect(resultado!.idLinea, 10);
    expect(resultado!.cambios, hasLength(1));
    expect(resultado!.cambios.single.tipo, 'normal');
    expect(resultado!.cambios.single.monto, 4.25);
    expect(resultado!.tiposRestablecer, isEmpty);
  });

  testWidgets('cancelar cierra el formulario sin resultado', (tester) async {
    TarifaLineaFormResultado? resultado = const TarifaLineaFormResultado(
      idLinea: 99,
      cambios: [],
      tiposRestablecer: [],
    );
    await abrirFormulario(tester, (r) => resultado = r);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(resultado, isNull);
  });

  testWidgets('en web el formulario usa un ancho mayor a 640', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await abrirFormulario(tester, (_) {});

    final dialogo = tester.widget<ConstrainedBox>(
      find.byKey(const Key('tarifa-linea-form-constrained')),
    );
    expect(dialogo.constraints.maxWidth, greaterThanOrEqualTo(640));
  });
}
