import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/tarifas_screen.dart';
import 'package:trufi/control/tarifas_linea/tarifa_distancia_modelo.dart';
import 'package:trufi/control/tarifas_linea/tarifa_linea_modelo.dart';
import 'package:trufi/control/tarifas_linea/tarifa_linea_repositorio.dart';
import 'package:trufi/control/tarifas_linea/tarifas_por_linea_view.dart';

class FakeTarifasRepositorio implements TarifasRepositorio {
  FakeTarifasRepositorio({List<Map<String, dynamic>>? filas})
    : _filas = List<Map<String, dynamic>>.from(filas ?? const []);

  final List<Map<String, dynamic>> _filas;
  int cargas = 0;
  int fallosDeCarga = 0;
  final List<Map<String, dynamic>> creaciones = [];
  final List<Map<String, dynamic>> actualizaciones = [];
  final List<int> eliminaciones = [];

  @override
  Future<List<Map<String, dynamic>>> getTarifas() async {
    cargas++;
    if (fallosDeCarga > 0) {
      fallosDeCarga--;
      throw StateError('No se pudo cargar tarifas');
    }
    return List<Map<String, dynamic>>.from(_filas);
  }

  @override
  Future<void> crearTarifa({
    required String tipo,
    required double monto,
    String? descripcion,
    ConfigTarifaDistancia? distancia,
  }) async {
    creaciones.add({
      'tipo': tipo,
      'monto': monto,
      'descripcion': descripcion,
      if (distancia?.porDistancia ?? false) 'distancia': distancia,
    });
    _filas.add({
      'id_tarifa': _filas.length + 1,
      'id': _filas.length + 1,
      'tipo': tipo,
      'monto': monto,
      'descripcion': descripcion ?? '',
      'activo': true,
      'updated_at': '2026-01-02T03:04:05Z',
      ...?distancia?.toRow(),
    });
  }

  @override
  Future<void> actualizarTarifa({
    required int idTarifa,
    required double monto,
    String? tipo,
    String? descripcion,
    bool? activo,
    ConfigTarifaDistancia? distancia,
  }) async {
    actualizaciones.add({
      'idTarifa': idTarifa,
      'monto': monto,
      'tipo': tipo,
      'descripcion': descripcion,
      'activo': activo,
      if (distancia?.porDistancia ?? false) 'distancia': distancia,
    });
    final indice = _filas.indexWhere(
      (f) => f['id_tarifa'] == idTarifa || f['id'] == idTarifa,
    );
    if (indice >= 0) {
      _filas[indice] = {
        ..._filas[indice],
        'monto': monto,
        'tipo': ?tipo,
        'descripcion': ?descripcion,
        'activo': ?activo,
        ...?distancia?.toRow(),
      };
    }
  }

  @override
  Future<void> eliminarTarifa(int idTarifa) async {
    eliminaciones.add(idTarifa);
    _filas.removeWhere(
      (f) => f['id_tarifa'] == idTarifa || f['id'] == idTarifa,
    );
  }
}

class FakeTarifasPorLineaRepositorio implements TarifasPorLineaRepositorio {
  @override
  Future<List<TarifaGlobal>> obtenerTarifasGlobales() async => const [];

  @override
  Future<List<LineaTarifa>> obtenerLineas() async => const [];

  @override
  Future<List<TarifaLineaOverride>> obtenerSobrescrituras({
    int? idLinea,
  }) async => const [];

  @override
  Future<List<ConfigTarifaDistanciaLinea>>
  obtenerConfiguracionesDistancia() async => const [];

  @override
  Future<void> guardarCambios({
    required int idLinea,
    required List<TarifaLineaCambio> cambios,
    required List<String> tiposRestablecer,
    ConfigTarifaDistanciaLinea? distancia,
  }) async {}
}

List<Map<String, dynamic>> filasDeTarifas() => [
  {
    'id_tarifa': 1,
    'id': 1,
    'tipo': 'Normal',
    'monto': 3.5,
    'descripcion': 'Tarifa general',
    'activo': true,
    'updated_at': '2026-01-02T03:04:05Z',
  },
  {
    'id_tarifa': 2,
    'id': 2,
    'tipo': 'Estudiante',
    'monto': 2.5,
    'descripcion': 'Con credencial',
    'activo': false,
    'updated_at': '2026-01-03T10:20:30Z',
  },
  {
    'id_tarifa': 3,
    'id': 3,
    'tipo': 'Tercera edad',
    'monto': 1.5,
    'descripcion': '',
    'activo': true,
    'updated_at': '2026-01-04T11:00:00Z',
  },
];

void main() {
  Future<void> abrirPantalla(
    WidgetTester tester,
    FakeTarifasRepositorio repositorio,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TarifasScreen(
            repositorio: repositorio,
            tarifasPorLineaRepositorio: FakeTarifasPorLineaRepositorio(),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pumpAndSettle();
  }

  Future<void> tocar(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  bool valorInterruptor(WidgetTester tester, Finder finder) {
    final widget = tester.widget(finder);
    if (widget is Switch) return widget.value;
    if (widget is SwitchListTile) return widget.value;
    throw TestFailure('El interruptor no es Switch ni SwitchListTile');
  }

  testWidgets('carga y muestra las tarifas existentes', (tester) async {
    final repositorio = FakeTarifasRepositorio(filas: filasDeTarifas());

    await abrirPantalla(tester, repositorio);

    expect(repositorio.cargas, 1);
    expect(find.byKey(const Key('tarifas-nueva')), findsOneWidget);
    expect(find.byKey(const Key('tarifas-lista')), findsOneWidget);
    expect(find.byKey(const Key('tarifas-item-1')), findsOneWidget);
    expect(find.byKey(const Key('tarifas-item-2')), findsOneWidget);
    expect(find.byKey(const Key('tarifas-item-3')), findsOneWidget);
    expect(find.text('Normal'), findsWidgets);
    expect(find.textContaining('3.50'), findsWidgets);
  });

  testWidgets('muestra el estado vacío cuando no hay tarifas', (tester) async {
    final repositorio = FakeTarifasRepositorio();

    await abrirPantalla(tester, repositorio);

    expect(find.byKey(const Key('tarifas-vacio')), findsOneWidget);
    expect(find.byKey(const Key('tarifas-lista')), findsNothing);
  });

  testWidgets('crea una tarifa con valores recortados y recarga la lista', (
    tester,
  ) async {
    final repositorio = FakeTarifasRepositorio(filas: filasDeTarifas());
    await abrirPantalla(tester, repositorio);

    await tocar(tester, find.byKey(const Key('tarifas-nueva')));
    await tester.enterText(find.byKey(const Key('tarifa-tipo')), '  Normal  ');
    await tester.enterText(find.byKey(const Key('tarifa-monto')), ' 3,50 ');
    await tester.enterText(
      find.byKey(const Key('tarifa-descripcion')),
      '  Tarifa general  ',
    );
    await tocar(tester, find.byKey(const Key('tarifa-guardar')));

    expect(repositorio.creaciones, [
      {'tipo': 'Normal', 'monto': 3.5, 'descripcion': 'Tarifa general'},
    ]);
    expect(repositorio.cargas, greaterThanOrEqualTo(2));
  });

  testWidgets('edita tipo, monto y descripción conservando el activo', (
    tester,
  ) async {
    final repositorio = FakeTarifasRepositorio(filas: filasDeTarifas());
    await abrirPantalla(tester, repositorio);

    await tocar(tester, find.byKey(const Key('tarifas-editar-1')));
    await tester.enterText(find.byKey(const Key('tarifa-tipo')), 'Estudiante');
    await tester.enterText(find.byKey(const Key('tarifa-monto')), '5,25');
    await tester.enterText(
      find.byKey(const Key('tarifa-descripcion')),
      'Tarifa editada',
    );
    await tocar(tester, find.byKey(const Key('tarifa-guardar')));

    expect(repositorio.actualizaciones, [
      {
        'idTarifa': 1,
        'monto': 5.25,
        'tipo': 'Estudiante',
        'descripcion': 'Tarifa editada',
        'activo': true,
      },
    ]);
    expect(repositorio.cargas, greaterThanOrEqualTo(2));
  });

  testWidgets('el interruptor de activo llama actualizarTarifa', (
    tester,
  ) async {
    final repositorio = FakeTarifasRepositorio(filas: filasDeTarifas());
    await abrirPantalla(tester, repositorio);

    final interruptor = find.byKey(const Key('tarifas-activo-2'));
    expect(valorInterruptor(tester, interruptor), isFalse);

    await tocar(tester, interruptor);

    expect(repositorio.actualizaciones, hasLength(1));
    expect(repositorio.actualizaciones.single['idTarifa'], 2);
    expect(repositorio.actualizaciones.single['activo'], isTrue);
    expect(repositorio.actualizaciones.single['monto'], 2.5);
  });

  testWidgets('eliminar pide confirmación antes de llamar eliminarTarifa', (
    tester,
  ) async {
    final repositorio = FakeTarifasRepositorio(filas: filasDeTarifas());
    await abrirPantalla(tester, repositorio);

    await tocar(tester, find.byKey(const Key('tarifas-eliminar-3')));
    expect(find.text('Eliminar tarifa'), findsOneWidget);

    await tocar(tester, find.text('Cancelar'));
    expect(repositorio.eliminaciones, isEmpty);

    await tocar(tester, find.byKey(const Key('tarifas-eliminar-3')));
    await tocar(tester, find.text('Eliminar'));

    expect(repositorio.eliminaciones, [3]);
    expect(repositorio.cargas, greaterThanOrEqualTo(2));
  });

  testWidgets('un error de carga muestra tarifas-error y permite reintentar', (
    tester,
  ) async {
    final repositorio = FakeTarifasRepositorio(filas: filasDeTarifas())
      ..fallosDeCarga = 1;

    await abrirPantalla(tester, repositorio);

    expect(find.byKey(const Key('tarifas-error')), findsOneWidget);
    expect(find.byKey(const Key('tarifas-reintentar')), findsOneWidget);
    expect(find.byKey(const Key('tarifas-lista')), findsNothing);

    await tocar(tester, find.byKey(const Key('tarifas-reintentar')));

    expect(find.byKey(const Key('tarifas-error')), findsNothing);
    expect(find.byKey(const Key('tarifas-lista')), findsOneWidget);
    expect(find.byKey(const Key('tarifas-item-1')), findsOneWidget);
    expect(repositorio.cargas, 2);
  });

  testWidgets('ofrece accesos a tarifas por línea y su historial', (
    tester,
  ) async {
    final repositorio = FakeTarifasRepositorio(filas: filasDeTarifas());
    await abrirPantalla(tester, repositorio);

    expect(find.byKey(const Key('tarifas-por-linea')), findsOneWidget);
    expect(find.byKey(const Key('tarifas-historial-lineas')), findsOneWidget);

    await tocar(tester, find.byKey(const Key('tarifas-por-linea')));
    expect(find.byType(TarifasPorLineaView), findsOneWidget);
  });

  testWidgets('crea una tarifa con precio por distancia', (tester) async {
    final repositorio = FakeTarifasRepositorio(filas: filasDeTarifas());
    await abrirPantalla(tester, repositorio);

    await tocar(tester, find.byKey(const Key('tarifas-nueva')));
    await tester.enterText(find.byKey(const Key('tarifa-tipo')), 'Normal');
    await tester.enterText(find.byKey(const Key('tarifa-monto')), '3.50');

    await tocar(tester, find.byKey(const Key('tarifa-por-distancia')));
    await tester.ensureVisible(find.byKey(const Key('tarifa-precio-km')));
    await tester.enterText(find.byKey(const Key('tarifa-precio-km')), '1,50');
    await tester.pump();
    await tocar(tester, find.byKey(const Key('tarifa-guardar')));

    final distancia =
        repositorio.creaciones.single['distancia'] as ConfigTarifaDistancia;
    expect(distancia.porDistancia, isTrue);
    expect(distancia.modo, ModoTarifaDistancia.basePorKm);
    expect(distancia.precioPorKm, 1.5);

    await tester.scrollUntilVisible(
      find.byKey(const Key('tarifas-distancia-4')),
      200,
    );
    expect(find.byKey(const Key('tarifas-distancia-4')), findsOneWidget);
  });

  testWidgets('muestra la insignia de distancia de una tarifa existente', (
    tester,
  ) async {
    final filas = filasDeTarifas();
    filas[0] = {
      ...filas[0],
      'updated_at': '2026-01-05T08:00:00Z',
      'por_distancia': true,
      'modo_distancia': 'precios_direccion',
      'precio_ida': 5,
      'precio_vuelta': 6,
    };
    final repositorio = FakeTarifasRepositorio(filas: filas);
    await abrirPantalla(tester, repositorio);

    expect(find.byKey(const Key('tarifas-distancia-1')), findsOneWidget);
    expect(
      find.textContaining('Ida Bs. 5.00 · Vuelta Bs. 6.00'),
      findsOneWidget,
    );
  });
}
