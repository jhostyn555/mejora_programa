import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/dashboard_stats.dart';

void main() {
  test('contarVehiculosDeChoferes ignora vehiculos sin chofer registrado', () {
    final cantidad = contarVehiculosDeChoferes(
      perfiles: [
        {'id': 'u1', 'role': 'chofer'},
        {'id': 'u2', 'role': 'transportista'},
        {'id': 'u3', 'role': 'cliente'},
      ],
      personas: [
        {'id_persona': 10, 'id_usuario': 'u1'},
        {'id_persona': 20, 'id_usuario': 'u2'},
        {'id_persona': 30, 'id_usuario': 'u3'},
      ],
      choferes: [
        {'id_chofer': 100, 'id_persona': 10},
        {'id_chofer': 200, 'id_persona': 20},
        {'id_chofer': 300, 'id_persona': 30},
      ],
      vehiculos: [
        {'id_vehiculo': 1, 'id_chofer': 100},
        {'id_vehiculo': 2, 'id_chofer': 200},
        {'id_vehiculo': 3, 'id_chofer': 300},
        {'id_vehiculo': 4, 'id_chofer': null},
        {'id_vehiculo': 1, 'id_chofer': 100},
      ],
    );

    expect(cantidad, 2);
  });

  test('idsVehiculosChoferes es la misma base del total del dashboard', () {
    final ids = idsVehiculosChoferes(
      perfiles: [
        {'id': 'u1', 'role': 'chofer'},
        {'id': 'u2', 'role': 'cliente'},
      ],
      personas: [
        {'id_persona': 10, 'id_usuario': 'u1'},
        {'id_persona': 20, 'id_usuario': 'u2'},
      ],
      choferes: [
        {'id_chofer': 100, 'id_persona': 10},
        {'id_chofer': 200, 'id_persona': 20},
      ],
      vehiculos: [
        {'id_vehiculo': 1, 'id_chofer': 100},
        {'id_vehiculo': 2, 'id_chofer': 200},
        {'id_vehiculo': 1, 'id_chofer': 100},
      ],
    );

    expect(ids, {1});
    expect(
      ids.length,
      contarVehiculosDeChoferes(
        perfiles: [
          {'id': 'u1', 'role': 'chofer'},
          {'id': 'u2', 'role': 'cliente'},
        ],
        personas: [
          {'id_persona': 10, 'id_usuario': 'u1'},
          {'id_persona': 20, 'id_usuario': 'u2'},
        ],
        choferes: [
          {'id_chofer': 100, 'id_persona': 10},
          {'id_chofer': 200, 'id_persona': 20},
        ],
        vehiculos: [
          {'id_vehiculo': 1, 'id_chofer': 100},
          {'id_vehiculo': 2, 'id_chofer': 200},
          {'id_vehiculo': 1, 'id_chofer': 100},
        ],
      ),
    );
  });

  test('distribucionChoferesPorLinea suma el total de choferes del rol', () {
    final perfiles = [
      {'id': 'u1', 'role': 'chofer'},
      {'id': 'u2', 'role': 'chofer'},
      {'id': 'u3', 'role': 'transportista'},
      {'id': 'u4', 'role': 'chofer'},
      {'id': 'u5', 'role': 'cliente'},
    ];
    final distribucion = distribucionChoferesPorLinea(
      perfiles: perfiles,
      personas: [
        {'id_persona': 10, 'id_usuario': 'u1'},
        {'id_persona': 20, 'id_usuario': 'u2'},
        {'id_persona': 30, 'id_usuario': 'u3'},
      ],
      choferes: [
        {'id_chofer': 100, 'id_persona': 10},
        {'id_chofer': 200, 'id_persona': 20},
        {'id_chofer': 300, 'id_persona': 30},
      ],
      vehiculos: [
        {'id_vehiculo': 1, 'id_chofer': 100, 'id_linea': 1},
        {'id_vehiculo': 2, 'id_chofer': 100, 'id_linea': 1},
        {'id_vehiculo': 3, 'id_chofer': 200, 'id_linea': null},
        {'id_vehiculo': 4, 'id_chofer': 999, 'id_linea': 1},
      ],
      lineas: [
        {'id_linea': 1, 'nombre_linea': 'Línea 1'},
      ],
    );

    expect(distribucion, [
      {'nombre_linea': 'Línea 1', 'cantidad_choferes': 1},
      {'nombre_linea': 'Sin línea', 'cantidad_choferes': 1},
      {'nombre_linea': 'Sin vehículo', 'cantidad_choferes': 2},
    ]);
    expect(
      distribucion.fold<int>(
        0,
        (total, fila) => total + (fila['cantidad_choferes'] as int),
      ),
      4,
    );
  });

  test(
    'ajustarConteoRoles mueve al usuario entre roles sin cambiar el total',
    () {
      final original = <String, int>{
        'cliente': 3,
        'chofer': 2,
        'control': 1,
        'admin': 1,
      };

      final ajustado = ajustarConteoRoles(
        original,
        rolAnterior: 'chofer',
        rolNuevo: 'control',
      );

      expect(ajustado['chofer'], 1);
      expect(ajustado['control'], 2);
      expect(ajustado.values.fold<int>(0, (a, b) => a + b), 7);
      expect(original['chofer'], 2);
    },
  );

  test('ajustarConteoRoles ignora cambios nulos o al mismo rol', () {
    final conteo = <String, int>{
      'cliente': 3,
      'chofer': 2,
      'control': 1,
      'admin': 1,
    };

    final mismo = ajustarConteoRoles(
      conteo,
      rolAnterior: 'chofer',
      rolNuevo: 'transportista',
    );
    final invalido = ajustarConteoRoles(
      conteo,
      rolAnterior: 'chofer',
      rolNuevo: 'INVALIDO',
    );

    expect(mismo, conteo);
    expect(invalido, conteo);
  });
}
