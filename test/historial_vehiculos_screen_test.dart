import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/historial_vehiculos_screen.dart';
import 'package:trufi/admin/vehiculo_historial.dart';

class _FakeHistorialDataSource implements HistorialVehiculosDataSource {
  _FakeHistorialDataSource(
    this._registros, {
    this.idsConViajes = const <int>{},
    this.viajes = const [],
  });

  final List<VehiculoRegistroHistorial> _registros;
  final Set<int> idsConViajes;
  final List<ViajeHistorialVehiculo> viajes;

  @override
  Future<List<VehiculoRegistroHistorial>> cargar() async =>
      List<VehiculoRegistroHistorial>.unmodifiable(_registros);

  @override
  Future<Set<int>> cargarIdsConViajes() async => idsConViajes;

  @override
  Future<List<ViajeHistorialVehiculo>> cargarViajes(int idVehiculo) async =>
      List<ViajeHistorialVehiculo>.unmodifiable(viajes);
}

void main() {
  testWidgets('muestra cada registro del historial de vehiculos', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HistorialVehiculosScreen(
            dataSource: _FakeHistorialDataSource([
              VehiculoRegistroHistorial(
                id: 1,
                placa: 'ABC-123',
                tipo: 'Trufi',
                marca: 'Toyota',
                modelo: 'Corolla',
                fecha: '2026-11-26 10:30',
                chofer: 'Ana Perez',
              ),
            ]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Historial de vehículos registrados (1)'), findsOneWidget);
    expect(find.text('ABC-123'), findsOneWidget);
    expect(find.textContaining('Trufi'), findsOneWidget);
    expect(find.textContaining('Toyota'), findsOneWidget);
    expect(find.textContaining('Corolla'), findsOneWidget);
    expect(find.text('2026-11-26 10:30'), findsOneWidget);
  });

  testWidgets('muestra estado vacio cuando no hay registros', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HistorialVehiculosScreen(
            dataSource: _FakeHistorialDataSource([]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No hay registros de vehículos'), findsOneWidget);
  });

  testWidgets('muestra el boton de historial solo con viajes del chofer', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HistorialVehiculosScreen(
            dataSource: _FakeHistorialDataSource(
              [
                VehiculoRegistroHistorial(
                  id: 1,
                  idVehiculo: 36,
                  placa: 'ABC-123',
                  tipo: 'Trufi',
                  marca: 'Toyota',
                  modelo: 'Corolla',
                  fecha: '2026-11-26 10:30',
                  chofer: 'Ana Perez',
                ),
                VehiculoRegistroHistorial(
                  id: 2,
                  idVehiculo: 37,
                  placa: 'XYZ-789',
                  tipo: 'Micro',
                  marca: 'Nissan',
                  modelo: 'Sentra',
                  fecha: '2026-11-26 11:30',
                  chofer: 'Luis Perez',
                ),
              ],
              idsConViajes: const {36},
              viajes: [
                ViajeHistorialVehiculo(
                  inicio: '2026-11-26 08:00',
                  fin: '2026-11-26 09:00',
                  observacion: 'Viaje de prueba',
                  pasajeros: 12,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('historial-registro-ABC-123')), findsOneWidget);
    expect(find.byKey(const Key('historial-registro-XYZ-789')), findsNothing);

    await tester.tap(find.byKey(const Key('historial-registro-ABC-123')));
    await tester.pumpAndSettle();

    expect(find.text('Historial de viajes'), findsOneWidget);
    expect(find.text('Viaje de prueba'), findsOneWidget);
    expect(find.textContaining('12 pasajeros'), findsOneWidget);
  });
}
