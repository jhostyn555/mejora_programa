import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/usuarios_por_rol.dart';

void main() {
  test('cada usuario se cuenta una sola vez por su rol actual', () {
    final usuarios = [
      {'role': 'cliente'},
      {'role': 'chofer'},
      {'role': 'control'},
      {'role': 'admin'},
      {'role': 'chofer'},
    ];

    final conteo = contarUsuariosPorRol(usuarios);

    expect(conteo['cliente'], 1);
    expect(conteo['chofer'], 2);
    expect(conteo['control'], 1);
    expect(conteo['admin'], 1);
    expect(conteo.values.reduce((a, b) => a + b), usuarios.length);
  });

  test('un cambio de rol no duplica al usuario en otra categoria', () {
    final usuarios = [
      {'role': 'cliente', 'requested_role': 'chofer'},
      {'role': 'chofer', 'requested_role': null},
    ];

    final conteo = contarUsuariosPorRol(usuarios);

    expect(conteo['cliente'], 1);
    expect(conteo['chofer'], 1);
    expect(conteo.values.reduce((a, b) => a + b), usuarios.length);
  });

  test('normaliza roles historicos y desconoce valores invalidos', () {
    final conteo = contarUsuariosPorRol([
      {'role': 'transportista'},
      {'role': 'INVALIDO'},
    ]);

    expect(conteo['chofer'], 1);
    expect(conteo.values.reduce((a, b) => a + b), 1);
  });
}
