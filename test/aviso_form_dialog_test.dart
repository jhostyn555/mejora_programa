import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/aviso_form_dialog.dart';

void main() {
  Future<void> abrirFormulario(
    WidgetTester tester,
    void Function(AvisoFormResultado?) onResultado,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                onResultado(await showAvisoFormDialog(context: context));
              },
              child: const Text('Abrir aviso'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir aviso'));
    await tester.pumpAndSettle();
  }

  testWidgets('valida que el título y el mensaje sean obligatorios', (
    tester,
  ) async {
    await abrirFormulario(tester, (_) {});

    await tester.tap(find.text('Publicar'));
    await tester.pumpAndSettle();

    expect(find.text('Escribe un título'), findsOneWidget);
    expect(find.text('Escribe el mensaje del aviso'), findsOneWidget);
  });

  testWidgets('devuelve el título y el mensaje escritos', (tester) async {
    AvisoFormResultado? resultado;
    await abrirFormulario(tester, (r) => resultado = r);

    await tester.enterText(
      find.byKey(const Key('aviso-titulo')),
      'Bloqueo en la 130',
    );
    await tester.enterText(
      find.byKey(const Key('aviso-mensaje')),
      'La ruta alterna estará disponible desde las 8:00.',
    );
    await tester.tap(find.text('Publicar'));
    await tester.pumpAndSettle();

    expect(resultado, isNotNull);
    expect(resultado!.titulo, 'Bloqueo en la 130');
    expect(
      resultado!.mensaje,
      'La ruta alterna estará disponible desde las 8:00.',
    );
  });

  testWidgets('en web el formulario usa un ancho mayor', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await abrirFormulario(tester, (_) {});

    final dialogo = tester.widget<ConstrainedBox>(
      find.byKey(const Key('aviso-form-constrained')),
    );
    expect(dialogo.constraints.maxWidth, greaterThanOrEqualTo(640));

    final mensaje = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const Key('aviso-mensaje')),
        matching: find.byType(TextField),
      ),
    );
    expect(mensaje.minLines, greaterThanOrEqualTo(4));
  });

  testWidgets('cancelar cierra el formulario sin resultado', (tester) async {
    AvisoFormResultado? resultado = const AvisoFormResultado(
      titulo: 'x',
      mensaje: 'y',
    );
    await abrirFormulario(tester, (r) => resultado = r);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(resultado, isNull);
  });
}
