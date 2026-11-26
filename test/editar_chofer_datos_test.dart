import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:trufi/admin/editar_chofer_datos.dart';

void main() {
  test('paramsAdminSaveDriverVehicle normaliza el payload', () {
    expect(
      paramsAdminSaveDriverVehicle(
        target: 'user-1',
        license: ' 1234567 ',
        plate: ' ab-123 ',
        type: 'Micro',
        description: ' Blanco ',
        seats: 12,
        lineId: 97,
      ),
      {
        'target': 'user-1',
        'p_license': '1234567',
        'p_plate': 'AB-123',
        'p_type': 'Micro',
        'p_description': 'Blanco',
        'p_seats': 12,
        'p_line': 97,
      },
    );
  });

  test('licenciaInicial limpia placeholders AUTO', () {
    expect(licenciaInicial('AUTO-1234'), '');
    expect(licenciaInicial(' auto-abc '), '');
    expect(licenciaInicial(' 1234567 '), '1234567');
    expect(licenciaInicial(null), '');
  });

  test('placaInicial limpia placeholders PEND', () {
    expect(placaInicial('PEND-abc123'), '');
    expect(placaInicial(' pend-abc123 '), '');
    expect(placaInicial(' ab-123 '), 'AB-123');
    expect(placaInicial(null), '');
  });

  test('validarAsientosAdmin respeta límites y ocupación', () {
    expect(validarAsientosAdmin('1'), isNull);
    expect(validarAsientosAdmin('100'), isNull);
    expect(validarAsientosAdmin('0'), 'Ingresa entre 1 y 100 asientos');
    expect(validarAsientosAdmin('101'), 'Ingresa entre 1 y 100 asientos');
    expect(validarAsientosAdmin('abc'), 'Ingresa entre 1 y 100 asientos');
    expect(
      validarAsientosAdmin('2', ocupados: 3),
      'Hay más pasajeros que la capacidad indicada',
    );
  });

  test(
    'datosChoferDesdeRespuesta elige el vehículo activo y tolera ids texto',
    () {
      final datos = datosChoferDesdeRespuesta(
        chofer: const {'licencia': 'AUTO-1234'},
        vehiculos: <dynamic>[
          {
            'id_vehiculo': '1',
            'placa': 'PEND-1234',
            'id_linea': '7',
            'activo': false,
            'tipo_vehiculo': 'Micro',
            'descripcion': 'Inactivo',
            'asientos_totales': '1',
            'asientos_ocupados': '0',
          },
          {
            'id_vehiculo': '2',
            'placa': 'ab-123',
            'id_linea': '97',
            'activo': true,
            'tipo_vehiculo': 'Coaster',
            'descripcion': 'Activo',
            'asientos_totales': '20',
            'asientos_ocupados': '3',
          },
        ],
        lineas: <dynamic>[
          {'id_linea': 7, 'nombre_linea': 'Línea 7'},
          {'id_linea': 97, 'nombre_linea': 'Línea 97'},
        ],
      );

      expect(datos.licencia, '');
      expect(datos.placa, 'AB-123');
      expect(datos.tipo, 'Coaster');
      expect(datos.descripcion, 'Activo');
      expect(datos.asientos, '20');
      expect(datos.asientosOcupados, 3);
      expect(datos.idLinea, 97);
      expect(datos.lineas.length, 2);
    },
  );

  test('datosChoferDesdeRespuesta usa el vehículo activo de mayor id', () {
    final datos = datosChoferDesdeRespuesta(
      chofer: const {'licencia': '1234'},
      vehiculos: <dynamic>[
        {
          'id_vehiculo': 3,
          'placa': 'ACTIVA-3',
          'id_linea': 7,
          'activo': true,
          'asientos_ocupados': 0,
        },
        {
          'id_vehiculo': 9,
          'placa': 'ACTIVA-9',
          'id_linea': 7,
          'activo': true,
          'asientos_ocupados': 0,
        },
      ],
      lineas: <dynamic>[
        {'id_linea': 7, 'nombre_linea': 'Línea 7'},
      ],
    );

    expect(datos.placa, 'ACTIVA-9');
  });

  test('datosChoferDesdeRespuesta descarta línea ausente', () {
    final datos = datosChoferDesdeRespuesta(
      chofer: const {'licencia': '1234'},
      vehiculos: <dynamic>[
        {
          'id_vehiculo': 1,
          'placa': 'AB-1',
          'id_linea': 55,
          'activo': true,
          'asientos_ocupados': 0,
        },
      ],
      lineas: <dynamic>[
        {'id_linea': 7, 'nombre_linea': 'Línea 7'},
      ],
    );

    expect(datos.idLinea, isNull);
  });

  test('mensajeErrorEditarChofer muestra errores conocidos', () {
    expect(
      mensajeErrorEditarChofer(
        StateError('El usuario aún no tiene registro de chofer.'),
      ),
      'El usuario aún no tiene registro de chofer.',
    );
    expect(
      mensajeErrorEditarChofer(
        StateError('El usuario aún no tiene registro de chofer'),
      ),
      'El usuario aún no tiene registro de chofer.',
    );
    expect(
      mensajeErrorEditarChofer(
        StateError('El chofer no tiene vehículo activo'),
      ),
      'El chofer no tiene vehículo activo.',
    );
    expect(
      mensajeErrorEditarChofer(
        const PostgrestException(
          message: 'Solo un administrador puede editar datos de chofer',
        ),
      ),
      'No tienes permisos para editar estos datos.',
    );
    expect(
      mensajeErrorEditarChofer(
        const PostgrestException(
          message: 'DETAIL: fallo interno de base de datos',
        ),
      ),
      'No se pudo completar la operación. Revisa tu conexión e inténtalo otra vez.',
    );
    expect(
      mensajeErrorEditarChofer(StateError('DETAIL: fallo interno')),
      'No se pudo completar la operación. Revisa tu conexión e inténtalo otra vez.',
    );
    expect(
      mensajeErrorEditarChofer(Object()),
      'No se pudo completar la operación. Revisa tu conexión e inténtalo otra vez.',
    );
  });
}
