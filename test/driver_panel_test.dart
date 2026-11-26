import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/catalogo_vehiculo.dart';
import 'package:trufi/driver/driver_panel.dart';
import 'package:trufi/driver/driver_service.dart';

class FakeDriverService extends DriverService {
  int occupied = 0;
  bool registered = true;
  int saves = 0;
  Map<String, int?>? idsGuardados;
  @override
  Future<Map<String, dynamic>> load() async => {
    'licencia': '1234567',
    'vehicle': registered
        ? {
            'placa': '1234-ABC',
            'tipo_vehiculo': 'Trufi',
            'descripcion': 'Blanco',
            'asientos_totales': 2,
            'asientos_ocupados': occupied,
            'id_linea': 1,
          }
        : null,
    'lines': [
      {'id_linea': 1, 'nombre_linea': 'Línea 1'},
    ],
    'catalogo': CatalogoVehiculos(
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
    ),
  };
  @override
  Future<void> changeSeats(int delta) async {
    occupied += delta;
  }

  @override
  Future<String?> qrUrl() async => null;
  @override
  Future<void> save({
    required String license,
    required String plate,
    required String type,
    required String description,
    required int seats,
    required int lineId,
    int? idTipo,
    int? idMarca,
    int? idModelo,
  }) async {
    saves++;
    idsGuardados = {'tipo': idTipo, 'marca': idMarca, 'modelo': idModelo};
  }
}

void main() {
  test('QR accepts supported image signatures and rejects other data', () {
    expect(
      DriverService.qrImageType(
        Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 0]),
      ),
      'image/png',
    );
    expect(
      DriverService.qrImageType(
        Uint8List.fromList([255, 216, 255, 0, 0, 0, 0, 0, 0, 0, 0, 0]),
      ),
      'image/jpeg',
    );
    expect(
      DriverService.qrImageType(Uint8List.fromList('RIFFxxxxWEBP'.codeUnits)),
      'image/webp',
    );
    expect(
      DriverService.qrImageType(
        Uint8List.fromList('<svg>invalid</svg>'.codeUnits),
      ),
      isNull,
    );
    expect(DriverService.qrImageType(Uint8List(0)), isNull);
  });
  test('DriverService.saveParams incluye los ids del catalogo', () {
    final params = DriverService.saveParams(
      license: ' LIC-1 ',
      plate: ' trufi-1 ',
      type: 'Trufi',
      description: '  Rojo  ',
      seats: 20,
      lineId: 7,
      idTipo: 1,
      idMarca: 10,
      idModelo: 100,
    );

    expect(params['p_id_tipo'], 1);
    expect(params['p_id_marca'], 10);
    expect(params['p_id_modelo'], 100);
    expect(params['p_plate'], 'TRUFI-1');
  });

  testWidgets('mobile panel supports enlarged text without overflow', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 800),
            textScaler: TextScaler.linear(1.4),
          ),
          child: Scaffold(body: DriverPanel(service: FakeDriverService())),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Subir o cambiar QR'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
  testWidgets('seat controls respect empty and full capacity', (tester) async {
    final service = FakeDriverService();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: DriverPanel(service: service)),
      ),
    );
    await tester.pumpAndSettle();
    final down = find.widgetWithText(FilledButton, 'Baja pasajero');
    final up = find.widgetWithText(FilledButton, 'Sube pasajero');
    expect(tester.widget<FilledButton>(down).onPressed, isNull);
    await tester.ensureVisible(up);
    await tester.pumpAndSettle();
    await tester.tap(up);
    await tester.pumpAndSettle();
    await tester.tap(up);
    await tester.pumpAndSettle();
    expect(service.occupied, 2);
    expect(tester.widget<FilledButton>(up).onPressed, isNull);
    expect(tester.widget<FilledButton>(down).onPressed, isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'registration validates required fields and offers vehicle types',
    (tester) async {
      final service = FakeDriverService()..registered = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: DriverPanel(service: service)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Registrar mi vehículo'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Guardar datos'));
      await tester.tap(find.text('Guardar datos'));
      await tester.pumpAndSettle();
      expect(service.saves, 0);
      expect(find.text('Escribe la placa'), findsOneWidget);
      final types = find.byType(DropdownButtonFormField<String>);
      await tester.ensureVisible(types);
      await tester.tap(types);
      await tester.pumpAndSettle();
      expect(find.text('Micro'), findsWidgets);
      expect(find.text('Coaster'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('guarda los ids del catalogo seleccionados', (tester) async {
    final service = FakeDriverService()..registered = false;
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: DriverPanel(service: service))),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Registrar mi vehículo'));
    await tester.pumpAndSettle();

    Future<void> llenar(Key key, String texto) async {
      final finder = find.byKey(key);
      await tester.ensureVisible(finder);
      await tester.enterText(finder, texto);
      await tester.pumpAndSettle();
    }

    Future<void> seleccionar(Key key, String texto) async {
      final finder = find.byKey(key);
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
      await tester.tap(find.text(texto).last);
      await tester.pumpAndSettle();
    }

    await llenar(const Key('driver-licencia'), '1234567');
    await llenar(const Key('driver-placa'), 'ABC-123');
    await llenar(const Key('driver-descripcion'), 'Rojo');
    await llenar(const Key('driver-asientos'), '4');
    await seleccionar(const Key('driver-tipo'), 'Trufi');
    await seleccionar(const Key('driver-marca'), 'Toyota');
    await seleccionar(const Key('driver-modelo'), 'Corolla');
    await seleccionar(const Key('driver-linea'), 'Línea 1');

    final guardar = find.text('Guardar datos');
    await tester.ensureVisible(guardar);
    await tester.tap(guardar);
    await tester.pumpAndSettle();

    expect(service.idsGuardados, {
      'tipo': 1,
      'marca': 10,
      'modelo': 100,
    });
  });
}
