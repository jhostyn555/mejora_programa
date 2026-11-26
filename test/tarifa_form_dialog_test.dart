import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/tarifa.dart';
import 'package:trufi/admin/tarifa_form_dialog.dart';

void main() {
  Future<void> abrirFormulario(
    WidgetTester tester,
    void Function(TarifaFormResultado?) onResultado, {
    Tarifa? tarifa,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                onResultado(
                  await showTarifaFormDialog(context: context, tarifa: tarifa),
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

  bool valorInterruptor(WidgetTester tester) {
    final widget = tester.widget(find.byKey(const Key('tarifa-activo')));
    if (widget is Switch) return widget.value;
    if (widget is SwitchListTile) return widget.value;
    throw TestFailure('tarifa-activo no es Switch ni SwitchListTile');
  }

  testWidgets('muestra todos los campos y los botones Cancelar y Guardar', (
    tester,
  ) async {
    await abrirFormulario(tester, (_) {});

    expect(find.byKey(const Key('tarifa-form-constrained')), findsOneWidget);
    expect(find.byKey(const Key('tarifa-tipo')), findsOneWidget);
    expect(find.byKey(const Key('tarifa-monto')), findsOneWidget);
    expect(find.byKey(const Key('tarifa-descripcion')), findsOneWidget);
    expect(find.byKey(const Key('tarifa-activo')), findsOneWidget);
    expect(find.byKey(const Key('tarifa-guardar')), findsOneWidget);
    expect(find.text('Cancelar'), findsOneWidget);
    expect(find.text('Guardar'), findsOneWidget);
  });

  testWidgets('valida tipo y monto obligatorios con mensajes exactos', (
    tester,
  ) async {
    await abrirFormulario(tester, (_) {});

    await tester.tap(find.byKey(const Key('tarifa-guardar')));
    await tester.pumpAndSettle();

    expect(find.text('Escribe el tipo de tarifa'), findsOneWidget);
    expect(find.text('Escribe el monto'), findsOneWidget);
    expect(find.byKey(const Key('tarifa-form-constrained')), findsOneWidget);
  });

  testWidgets('los validadores del formulario rechazan montos inválidos', (
    tester,
  ) async {
    await abrirFormulario(tester, (_) {});

    expect(
      campo(tester, 'tarifa-monto').validator?.call('abc'),
      'El monto debe ser un número válido',
    );
    expect(
      campo(tester, 'tarifa-monto').validator?.call('-1'),
      'El monto no puede ser negativo',
    );
    expect(
      campo(tester, 'tarifa-monto').validator?.call('1.234'),
      'El monto debe tener máximo 2 decimales',
    );
    expect(campo(tester, 'tarifa-monto').validator?.call('3,50'), isNull);
  });

  testWidgets('los validadores del formulario limitan tipo y descripción', (
    tester,
  ) async {
    await abrirFormulario(tester, (_) {});

    expect(
      campo(tester, 'tarifa-tipo').validator?.call('x' * 41),
      'El tipo no puede superar 40 caracteres',
    );
    expect(
      campo(tester, 'tarifa-descripcion').validator?.call('a' * 201),
      'La descripción no puede superar 200 caracteres',
    );
  });

  testWidgets('devuelve el resultado recortado y acepta coma decimal', (
    tester,
  ) async {
    TarifaFormResultado? resultado;
    await abrirFormulario(tester, (r) => resultado = r);

    final activoInicial = valorInterruptor(tester);
    await tester.enterText(
      find.byKey(const Key('tarifa-tipo')),
      '  Normal  ',
    );
    await tester.enterText(find.byKey(const Key('tarifa-monto')), ' 3,50 ');
    await tester.enterText(
      find.byKey(const Key('tarifa-descripcion')),
      '  Tarifa general  ',
    );
    await tester.tap(find.byKey(const Key('tarifa-activo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tarifa-guardar')));
    await tester.pumpAndSettle();

    expect(resultado, isNotNull);
    expect(resultado!.tipo, 'Normal');
    expect(resultado.monto, 3.5);
    expect(resultado.descripcion, 'Tarifa general');
    expect(resultado.activo, isNot(activoInicial));
  });

  testWidgets('precarga los datos de la tarifa cuando se edita', (tester) async {
    await abrirFormulario(
      tester,
      (_) {},
      tarifa: Tarifa(
        id: 7,
        tipo: 'Estudiante',
        monto: 12.5,
        descripcion: 'Tarifa para estudiantes',
        activo: true,
        updatedAt: DateTime.utc(2026, 1, 2, 3, 4, 5),
      ),
    );

    expect(campo(tester, 'tarifa-tipo').controller!.text, 'Estudiante');
    expect(campo(tester, 'tarifa-monto').controller!.text, contains('12.5'));
    expect(
      campo(tester, 'tarifa-descripcion').controller!.text,
      'Tarifa para estudiantes',
    );
    expect(valorInterruptor(tester), isTrue);
    expect(find.text('Guardar'), findsOneWidget);
  });

  testWidgets('en web el formulario usa un ancho mayor a 640', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await abrirFormulario(tester, (_) {});

    final dialogo = tester.widget<ConstrainedBox>(
      find.byKey(const Key('tarifa-form-constrained')),
    );
    expect(dialogo.constraints.maxWidth, greaterThanOrEqualTo(640));
  });

  testWidgets('cancelar cierra el formulario sin resultado', (tester) async {
    TarifaFormResultado? resultado = const TarifaFormResultado(
      tipo: 'x',
      monto: 1,
      descripcion: 'y',
      activo: true,
    );
    await abrirFormulario(tester, (r) => resultado = r);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(resultado, isNull);
  });
}
