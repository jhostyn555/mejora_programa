import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/dashboard_stats.dart';
import 'package:trufi/admin/vehiculo_historial.dart';

void main() {
  test('vehiculoHistorialDesdeFila usa snapshots del catalogo', () {
    final registro = vehiculoHistorialDesdeFila({
      'id_historial': 12,
      'id_vehiculo': 36,
      'placa': 'TRUFI-001',
      'tipo_nombre': 'Trufi',
      'marca_nombre': 'Toyota',
      'modelo_nombre': 'Corolla',
      'fecha': '2026-11-26T14:30:00Z',
      'chofer_nombre': 'Chofer Demo',
    });

    expect(registro.id, 12);
    expect(registro.idVehiculo, 36);
    expect(registro.placa, 'TRUFI-001');
    expect(registro.tipo, 'Trufi');
    expect(registro.marca, 'Toyota');
    expect(registro.modelo, 'Corolla');
    expect(registro.chofer, 'Chofer Demo');
  });

  test('vehiculoHistorialDesdeFila muestra guion cuando falta un dato', () {
    final registro = vehiculoHistorialDesdeFila({
      'placa': 'TRUFI-002',
      'tipo_nombre': null,
      'marca_nombre': null,
      'modelo_nombre': null,
      'chofer_nombre': null,
    });

    expect(registro.tipo, '—');
    expect(registro.marca, '—');
    expect(registro.modelo, '—');
    expect(registro.chofer, '—');
  });

  test('el historial usa los mismos vehiculos del total del dashboard', () {
    final perfiles = [
      {'id': 'u1', 'role': 'chofer'},
      {'id': 'u2', 'role': 'cliente'},
    ];
    final personas = [
      {'id_persona': 10, 'id_usuario': 'u1', 'nombre': 'Ana Perez'},
      {'id_persona': 20, 'id_usuario': 'u2', 'nombre': 'Cliente Demo'},
    ];
    final choferes = [
      {'id_chofer': 100, 'id_persona': 10},
      {'id_chofer': 200, 'id_persona': 20},
    ];
    final vehiculos = [
      {
        'id_vehiculo': 1,
        'id_chofer': 100,
        'placa': 'ABC-123',
        'tipo_vehiculo': 'Trufi',
        'id_tipo_vehiculo': 1,
        'id_marca_vehiculo': 1,
        'id_modelo_vehiculo': 1,
        'created_at': '2026-11-26T14:30:00Z',
      },
      {
        'id_vehiculo': 1,
        'id_chofer': 100,
        'placa': 'ABC-123',
        'tipo_vehiculo': 'Trufi',
        'created_at': '2026-11-26T14:30:00Z',
      },
      {
        'id_vehiculo': 2,
        'id_chofer': 200,
        'placa': 'XYZ-789',
        'tipo_vehiculo': 'Micro',
        'created_at': '2026-11-26T15:30:00Z',
      },
    ];
    final ids = idsVehiculosChoferes(
      perfiles: perfiles,
      personas: personas,
      choferes: choferes,
      vehiculos: vehiculos,
    );

    final registros = vehiculosHistorialDesdeVehiculos(
      idsVehiculos: ids,
      vehiculos: vehiculos,
      personas: personas,
      choferes: choferes,
      tipos: [
        {'id_tipo_vehiculo': 1, 'nombre': 'Trufi'},
      ],
      marcas: [
        {'id_marca_vehiculo': 1, 'nombre': 'Toyota'},
      ],
      modelos: [
        {'id_modelo': 1, 'nombre': 'Corolla'},
      ],
    );

    expect(registros, hasLength(1));
    expect(registros.single.idVehiculo, 1);
    expect(registros.single.placa, 'ABC-123');
    expect(registros.single.tipo, 'Trufi');
    expect(registros.single.marca, 'Toyota');
    expect(registros.single.modelo, 'Corolla');
    expect(registros.single.chofer, 'Ana Perez');
  });

  test(
    'vehiculosHistorialDesdeVehiculos no muestra ids de catalogo como texto',
    () {
      final registros = vehiculosHistorialDesdeVehiculos(
        idsVehiculos: const {1},
        vehiculos: [
          {
            'id_vehiculo': 1,
            'placa': 'ABC-123',
            'id_marca_vehiculo': 3,
            'id_modelo_vehiculo': 9,
          },
        ],
        personas: const [],
        choferes: const [],
        tipos: const [],
        marcas: const [],
        modelos: const [],
      );

      expect(registros.single.marca, '—');
      expect(registros.single.modelo, '—');
    },
  );

  test('viajesHistorialDesdeFilas conserva la informacion del chofer', () {
    final viajes = viajesHistorialDesdeFilas([
      {
        'fecha_inicio': '2026-11-26T08:00:00Z',
        'fecha_fin': '2026-11-26T09:00:00Z',
        'observacion_tiempo': 'Viaje de prueba',
        'cantidad_pasajeros': 12,
      },
    ]);

    expect(viajes, hasLength(1));
    expect(viajes.first.inicio, '2026-11-26 08:00');
    expect(viajes.first.fin, '2026-11-26 09:00');
    expect(viajes.first.observacion, 'Viaje de prueba');
    expect(viajes.first.pasajeros, 12);
  });

  test('fechaHistorialLegible formatea fecha UTC', () {
    expect(fechaHistorialLegible('2026-11-26T14:30:00Z'), '2026-11-26 14:30');
    expect(fechaHistorialLegible(null), '—');
    expect(fechaHistorialLegible('no-fecha'), '—');
  });
}
