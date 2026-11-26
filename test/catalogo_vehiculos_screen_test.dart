import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/catalogo_vehiculo.dart';
import 'package:trufi/admin/catalogo_vehiculos_screen.dart';

class _FakeCatalogoDataSource implements CatalogoVehiculosDataSource {
  _FakeCatalogoDataSource(this._catalogo);

  final CatalogoVehiculos _catalogo;
  final List<String> llamadas = [];

  @override
  Future<CatalogoVehiculos> cargar() async => _catalogo;

  @override
  Future<void> crearTipo({required String nombre}) async {
    llamadas.add('tipo:$nombre');
  }

  @override
  Future<void> crearMarca({required int idTipo, required String nombre}) async {
    llamadas.add('marca:$idTipo:$nombre');
  }

  @override
  Future<void> crearModelo({
    required int idTipo,
    required int idMarca,
    required String nombre,
  }) async {
    llamadas.add('modelo:$idTipo:$idMarca:$nombre');
  }
}

void main() {
  CatalogoVehiculos catalogo() => CatalogoVehiculos(
    tipos: const [
      TipoVehiculoCatalogo(id: 1, nombre: 'Trufi', activo: true),
    ],
    marcas: const [
      MarcaVehiculoCatalogo(
        id: 10,
        idTipo: 1,
        nombre: 'Toyota',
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
    ],
  );

  testWidgets('muestra tipos, marcas y modelos del catalogo', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CatalogoVehiculosScreen(dataSource: _FakeCatalogoDataSource(catalogo())),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Trufi'), findsWidgets);
    await tester.tap(find.byKey(const Key('catalogo-tab-marcas')));
    await tester.pumpAndSettle();
    expect(find.text('Toyota'), findsWidgets);
    await tester.tap(find.byKey(const Key('catalogo-tab-modelos')));
    await tester.pumpAndSettle();
    expect(find.text('Corolla'), findsWidgets);
  });

  testWidgets('crea un tipo de vehiculo', (tester) async {
    final fuente = _FakeCatalogoDataSource(catalogo());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: CatalogoVehiculosScreen(dataSource: fuente)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('crear-catalogo-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('catalogo-nombre')), 'Coaster');
    await tester.tap(find.text('Crear'));
    await tester.pumpAndSettle();

    expect(fuente.llamadas, ['tipo:Coaster']);
  });

  testWidgets('crea una marca dependiente del tipo', (tester) async {
    final fuente = _FakeCatalogoDataSource(catalogo());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: CatalogoVehiculosScreen(dataSource: fuente)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('catalogo-tab-marcas')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('crear-catalogo-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('catalogo-nombre')), 'Nissan');
    await tester.tap(find.text('Crear'));
    await tester.pumpAndSettle();

    expect(fuente.llamadas, ['marca:1:Nissan']);
  });

  testWidgets('crea un modelo dependiente del tipo y la marca', (tester) async {
    final fuente = _FakeCatalogoDataSource(catalogo());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: CatalogoVehiculosScreen(dataSource: fuente)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('catalogo-tab-modelos')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('crear-catalogo-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('catalogo-nombre')), 'Sentra');
    await tester.tap(find.text('Crear'));
    await tester.pumpAndSettle();

    expect(fuente.llamadas, ['modelo:1:10:Sentra']);
  });
}
