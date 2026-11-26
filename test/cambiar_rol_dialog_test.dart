import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/cambiar_rol_dialog.dart';
import 'package:trufi/auth/auth_service.dart';

void main() {
  List<Map<String, dynamic>> lineasDePrueba() => [
    {'id_linea': 11, 'nombre_linea': 'Línea 1'},
    {'id_linea': 22, 'nombre_linea': 'Línea 2'},
  ];

  Future<void> abrirDialogo(
    WidgetTester tester, {
    AppRole currentRole = AppRole.cliente,
    Size? mediaSize,
    Future<List<Map<String, dynamic>>> Function()? cargarLineas,
    required void Function(CambioRolResultado?) onResult,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: mediaSize == null
            ? null
            : (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(size: mediaSize),
                child: child!,
              ),
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                onResult(
                  await showCambiarRolDialog(
                    context: context,
                    usuario: const {'full_name': 'Ana'},
                    currentRole: currentRole,
                    cargarLineas: cargarLineas ?? () async => lineasDePrueba(),
                  ),
                );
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

  test('paramsAdminSetRoleConLinea conserva target, rol y línea', () {
    expect(paramsAdminSetRoleConLinea('user-1', AppRole.chofer, 117), {
      'target': 'user-1',
      'new_role': 'chofer',
      'p_linea': 117,
    });
    expect(paramsAdminSetRoleConLinea('user-1', AppRole.cliente, null), {
      'target': 'user-1',
      'new_role': 'cliente',
      'p_linea': null,
    });
  });

  test('mensajeErrorCambioRol muestra el motivo permitido', () {
    expect(
      mensajeErrorCambioRol(StateError('La línea 117 no está activa')),
      'La línea 117 no está activa',
    );
    expect(
      mensajeErrorCambioRol(StateError('El rol requiere una línea')),
      'Debe seleccionar una línea activa para chofer o control.',
    );
    expect(
      mensajeErrorCambioRol(StateError('fallo desconocido')),
      'No se pudo cambiar el rol. Revisa los datos e inténtalo otra vez.',
    );
  });

  test('rolRequiereLinea solo aplica a chofer y control', () {
    expect(rolRequiereLinea(AppRole.cliente), isFalse);
    expect(rolRequiereLinea(AppRole.admin), isFalse);
    expect(rolRequiereLinea(AppRole.chofer), isTrue);
    expect(rolRequiereLinea(AppRole.control), isTrue);
  });

  test('idLineaParaRol descarta la línea cuando el rol no la requiere', () {
    expect(idLineaParaRol(AppRole.cliente, 44), isNull);
    expect(idLineaParaRol(AppRole.chofer, 44), 44);
  });

  testWidgets('el diálogo es más ancho en web', (tester) async {
    await abrirDialogo(
      tester,
      mediaSize: const Size(1200, 800),
      onResult: (_) {},
    );

    final constrained = tester.widget<ConstrainedBox>(
      find.byKey(const Key('cambiar-rol-constrained')),
    );
    expect(constrained.constraints.maxWidth, 560);
  });

  testWidgets('el diálogo usa todo el ancho disponible en móvil', (
    tester,
  ) async {
    await abrirDialogo(
      tester,
      mediaSize: const Size(360, 800),
      onResult: (_) {},
    );

    final constrained = tester.widget<ConstrainedBox>(
      find.byKey(const Key('cambiar-rol-constrained')),
    );
    expect(constrained.constraints.maxWidth, double.infinity);
  });

  testWidgets('elegir chofer muestra la línea y permite confirmar', (
    tester,
  ) async {
    CambioRolResultado? resultado;
    await abrirDialogo(tester, onResult: (r) => resultado = r);

    expect(find.text('¿A qué línea vas a formar?'), findsNothing);

    await tester.tap(find.byType(DropdownButton<AppRole>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chofer').last);
    await tester.pumpAndSettle();

    expect(find.byType(CambiarRolDialog), findsOneWidget);
    expect(find.text('¿A qué línea vas a formar?'), findsOneWidget);
    final confirmar = find.widgetWithText(ElevatedButton, 'Confirmar');
    expect(tester.widget<ElevatedButton>(confirmar).onPressed, isNull);

    await tester.tap(find.byType(DropdownButton<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Línea 2'));
    await tester.pumpAndSettle();
    expect(tester.widget<ElevatedButton>(confirmar).onPressed, isNotNull);

    await tester.tap(confirmar);
    await tester.pumpAndSettle();

    expect(resultado, isNotNull);
    expect(resultado!.rol, AppRole.chofer);
    expect(resultado!.idLinea, 22);
    expect(resultado!.nombreLinea, 'Línea 2');
  });

  testWidgets('elegir cliente oculta la línea y la descarta', (tester) async {
    CambioRolResultado? resultado;
    await abrirDialogo(
      tester,
      currentRole: AppRole.chofer,
      onResult: (r) => resultado = r,
    );

    expect(find.text('¿A qué línea vas a formar?'), findsOneWidget);

    await tester.tap(find.byType(DropdownButton<AppRole>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cliente').last);
    await tester.pumpAndSettle();

    expect(find.text('¿A qué línea vas a formar?'), findsNothing);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Confirmar'));
    await tester.pumpAndSettle();

    expect(resultado, isNotNull);
    expect(resultado!.rol, AppRole.cliente);
    expect(resultado!.idLinea, isNull);
    expect(resultado!.nombreLinea, isNull);
  });

  testWidgets('muestra un error fijo si no se pueden cargar las líneas', (
    tester,
  ) async {
    await abrirDialogo(
      tester,
      currentRole: AppRole.chofer,
      cargarLineas: () async {
        throw StateError('boom');
      },
      onResult: (_) {},
    );

    expect(
      find.text('No se pudieron cargar las líneas. Intente nuevamente.'),
      findsOneWidget,
    );
    expect(find.widgetWithText(TextButton, 'Reintentar'), findsOneWidget);
    final confirmar = find.widgetWithText(ElevatedButton, 'Confirmar');
    expect(tester.widget<ElevatedButton>(confirmar).onPressed, isNull);
  });

  testWidgets('sin líneas activas no permite confirmar', (tester) async {
    await abrirDialogo(
      tester,
      currentRole: AppRole.chofer,
      cargarLineas: () async => const [],
      onResult: (_) {},
    );

    expect(find.text('No hay líneas activas disponibles.'), findsOneWidget);
    final confirmar = find.widgetWithText(ElevatedButton, 'Confirmar');
    expect(tester.widget<ElevatedButton>(confirmar).onPressed, isNull);
  });

  testWidgets('permite reasignar la línea manteniendo el mismo rol', (
    tester,
  ) async {
    CambioRolResultado? resultado;
    await abrirDialogo(
      tester,
      currentRole: AppRole.chofer,
      onResult: (r) => resultado = r,
    );

    await tester.tap(find.byType(DropdownButton<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Línea 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Confirmar'));
    await tester.pumpAndSettle();

    expect(resultado!.rol, AppRole.chofer);
    expect(resultado!.idLinea, 11);
    expect(resultado!.nombreLinea, 'Línea 1');
  });

  test('paramsCambioRol envía id, rol y línea al servicio', () {
    final params = paramsCambioRol(
      id: 'u-1',
      currentRole: AppRole.cliente,
      resultado: const CambioRolResultado(
        rol: AppRole.chofer,
        idLinea: 11,
        nombreLinea: 'Línea 1',
      ),
    );

    expect(params?.id, 'u-1');
    expect(params?.rol, AppRole.chofer);
    expect(params?.idLinea, 11);
  });

  test('paramsCambioRol descarta la línea para cliente', () {
    final params = paramsCambioRol(
      id: 'u-1',
      currentRole: AppRole.control,
      resultado: const CambioRolResultado(rol: AppRole.cliente, idLinea: null),
    );

    expect(params?.rol, AppRole.cliente);
    expect(params?.idLinea, isNull);
  });

  test('paramsCambioRol no llama al servicio si no hay cambio', () {
    final params = paramsCambioRol(
      id: 'u-1',
      currentRole: AppRole.cliente,
      resultado: const CambioRolResultado(rol: AppRole.cliente, idLinea: null),
    );

    expect(params, isNull);
  });

  test('paramsCambioRol conserva la línea al repetir chofer', () {
    final params = paramsCambioRol(
      id: 'u-1',
      currentRole: AppRole.chofer,
      resultado: const CambioRolResultado(
        rol: AppRole.chofer,
        idLinea: 22,
        nombreLinea: 'Línea 2',
      ),
    );

    expect(params?.rol, AppRole.chofer);
    expect(params?.idLinea, 22);
  });
}
