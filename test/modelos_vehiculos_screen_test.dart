import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/modelo_vehiculo.dart';
import 'package:trufi/admin/modelos_vehiculos_screen.dart';

class _FakeDataSource implements ModelosVehiculosDataSource {
  _FakeDataSource(this._modelos);

  final List<ModeloVehiculo> _modelos;
  final List<String> llamadas = [];
  int _nextId = 100;

  @override
  Future<List<ModeloVehiculo>> cargar() async =>
      List<ModeloVehiculo>.unmodifiable(_modelos);

  @override
  Future<void> crear({required String nombre, required String marca}) async {
    llamadas.add('crear:$nombre:$marca');
    _modelos.add(
      ModeloVehiculo(
        id: _nextId++,
        nombre: nombre.trim(),
        marca: marca.trim(),
        activo: true,
      ),
    );
  }

  @override
  Future<void> actualizar({
    required int id,
    required String nombre,
    required String marca,
    required bool activo,
  }) async {
    llamadas.add('actualizar:$id:$nombre:$marca:$activo');
    final indice = _modelos.indexWhere((m) => m.id == id);
    if (indice < 0) return;
    _modelos[indice] = ModeloVehiculo(
      id: id,
      nombre: nombre.trim(),
      marca: marca.trim(),
      activo: activo,
    );
  }

  @override
  Future<void> actualizarEstado({required int id, required bool activo}) async {
    llamadas.add('estado:$id:$activo');
    final indice = _modelos.indexWhere((m) => m.id == id);
    if (indice < 0) return;
    final actual = _modelos[indice];
    _modelos[indice] = ModeloVehiculo(
      id: actual.id,
      nombre: actual.nombre,
      marca: actual.marca,
      activo: activo,
    );
  }

  @override
  Future<void> eliminar(int id) async {
    llamadas.add('eliminar:$id');
    _modelos.removeWhere((m) => m.id == id);
  }
}

void main() {
  testWidgets('crea un modelo desde el dialogo', (tester) async {
    final fuente = _FakeDataSource([
      ModeloVehiculo(id: 1, nombre: 'Corolla', marca: 'Toyota', activo: true),
    ]);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ModelosVehiculosScreen(dataSource: fuente)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Corolla'), findsOneWidget);

    await tester.tap(find.byKey(const Key('crear-modelo-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('modelo-nombre')),
      '  Sentra  ',
    );
    await tester.enterText(find.byKey(const Key('modelo-marca')), 'Nissan');
    await tester.tap(find.text('Crear'));
    await tester.pumpAndSettle();

    expect(find.text('Nissan Sentra'), findsOneWidget);
    expect(fuente._modelos.length, 2);
  });

  testWidgets('valida campos obligatorios antes de crear', (tester) async {
    final fuente = _FakeDataSource([]);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ModelosVehiculosScreen(dataSource: fuente)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('crear-modelo-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Crear'));
    await tester.pumpAndSettle();

    expect(find.text('Ingrese el nombre'), findsOneWidget);
    expect(fuente._modelos, isEmpty);
  });

  testWidgets('rechaza modelos duplicados sin llamar al datasource', (
    tester,
  ) async {
    final fuente = _FakeDataSource([
      ModeloVehiculo(id: 1, nombre: 'Corolla', marca: 'Toyota', activo: true),
    ]);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ModelosVehiculosScreen(dataSource: fuente)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('crear-modelo-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('modelo-nombre')),
      '  corolla  ',
    );
    await tester.enterText(find.byKey(const Key('modelo-marca')), 'TOYOTA');
    await tester.tap(find.text('Crear'));
    await tester.pumpAndSettle();

    expect(
      find.text('Ya existe un modelo con el mismo nombre y marca.'),
      findsOneWidget,
    );
    expect(fuente.llamadas, isEmpty);
    expect(fuente._modelos.length, 1);
  });

  testWidgets('el toggle solo actualiza el estado del modelo', (tester) async {
    final fuente = _FakeDataSource([
      ModeloVehiculo(id: 1, nombre: 'Corolla', marca: 'Toyota', activo: true),
    ]);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ModelosVehiculosScreen(dataSource: fuente)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(fuente.llamadas, ['estado:1:false']);
    expect(find.text('Inactivo'), findsOneWidget);
  });
}
