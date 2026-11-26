import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/usuarios_por_linea.dart';
import 'package:trufi/auth/auth_service.dart';

void main() {
  List<Map<String, dynamic>> lineasDePrueba() => [
    {'id_linea': 11, 'nombre_linea': 'Línea 11'},
    {'id_linea': 22, 'nombre_linea': 'Línea 22'},
  ];

  List<Map<String, dynamic>> personasDePrueba() => [
    {'id_persona': 1, 'id_usuario': 'u-chofer'},
    {'id_persona': 2, 'id_usuario': 'u-control'},
    {'id_persona': 3, 'id_usuario': 'u-cliente'},
  ];

  test('asignacionesLineaPorUsuario separa chofer y control', () {
    final asignaciones = asignacionesLineaPorUsuario(
      personas: personasDePrueba(),
      choferes: [
        {'id_chofer': 10, 'id_persona': 1, 'activo': true},
      ],
      controles: [
        {'id_control': 20, 'id_persona': 2, 'id_linea': 22, 'activo': true},
      ],
      vehiculos: [
        {'id_vehiculo': 30, 'id_chofer': 10, 'id_linea': 11, 'activo': true},
      ],
      lineas: lineasDePrueba(),
    );

    expect(asignaciones.porChofer['u-chofer'], {
      'id_linea': 11,
      'nombre_linea': 'Línea 11',
    });
    expect(asignaciones.porControl['u-control'], {
      'id_linea': 22,
      'nombre_linea': 'Línea 22',
    });
    expect(asignaciones.porChofer.containsKey('u-control'), isFalse);
    expect(asignaciones.porControl.containsKey('u-chofer'), isFalse);
  });

  test('asignacionesLineaPorUsuario ignora asignaciones inactivas', () {
    final asignaciones = asignacionesLineaPorUsuario(
      personas: personasDePrueba(),
      choferes: [
        {'id_chofer': 10, 'id_persona': 1, 'activo': true},
      ],
      controles: [
        {'id_control': 20, 'id_persona': 2, 'id_linea': 22, 'activo': false},
      ],
      vehiculos: [
        {'id_vehiculo': 30, 'id_chofer': 10, 'id_linea': 11, 'activo': false},
      ],
      lineas: lineasDePrueba(),
    );

    expect(asignaciones.porChofer, isEmpty);
    expect(asignaciones.porControl, isEmpty);
  });

  test('asignacionesLineaPorUsuario usa nombre de línea por defecto', () {
    final asignaciones = asignacionesLineaPorUsuario(
      personas: personasDePrueba(),
      choferes: const [],
      controles: [
        {'id_control': 20, 'id_persona': 2, 'id_linea': 99, 'activo': true},
      ],
      vehiculos: const [],
      lineas: lineasDePrueba(),
    );

    expect(asignaciones.porControl['u-control']?['nombre_linea'], 'Línea 99');
  });

  test('asignacionesLineaPorUsuario elige el vehículo activo de mayor id', () {
    final asignaciones = asignacionesLineaPorUsuario(
      personas: personasDePrueba(),
      choferes: [
        {'id_chofer': 10, 'id_persona': 1, 'activo': true},
      ],
      controles: const [],
      vehiculos: [
        {'id_vehiculo': 31, 'id_chofer': 10, 'id_linea': 22, 'activo': true},
        {'id_vehiculo': 30, 'id_chofer': 10, 'id_linea': 11, 'activo': true},
      ],
      lineas: lineasDePrueba(),
    );

    expect(asignaciones.porChofer['u-chofer']?['id_linea'], 22);
  });

  test('enriquecerUsuariosConLinea elige la línea según el rol actual', () {
    final asignaciones = asignacionesLineaPorUsuario(
      personas: [
        {'id_persona': 1, 'id_usuario': 'u-1'},
      ],
      choferes: [
        {'id_chofer': 10, 'id_persona': 1, 'activo': true},
      ],
      controles: [
        {'id_control': 20, 'id_persona': 1, 'id_linea': 22, 'activo': true},
      ],
      vehiculos: [
        {'id_vehiculo': 30, 'id_chofer': 10, 'id_linea': 11, 'activo': true},
      ],
      lineas: lineasDePrueba(),
    );

    final enriquecidos = enriquecerUsuariosConLinea(
      usuarios: [
        {'id': 'u-1', 'role': 'chofer'},
        {'id': 'u-1', 'role': 'control'},
      ],
      asignaciones: asignaciones,
    );

    expect(enriquecidos[0]['id_linea'], 11);
    expect(enriquecidos[1]['id_linea'], 22);
  });

  test(
    'enriquecerUsuariosConLinea respeta roles heredados de transportista',
    () {
      final asignaciones = asignacionesLineaPorUsuario(
        personas: [
          {'id_persona': 1, 'id_usuario': 'u-legacy'},
        ],
        choferes: [
          {'id_chofer': 10, 'id_persona': 1, 'activo': true},
        ],
        controles: [
          {'id_control': 20, 'id_persona': 1, 'id_linea': 22, 'activo': true},
        ],
        vehiculos: [
          {'id_vehiculo': 30, 'id_chofer': 10, 'id_linea': 11, 'activo': true},
        ],
        lineas: lineasDePrueba(),
      );

      final enriquecidos = enriquecerUsuariosConLinea(
        usuarios: [
          {'id': 'u-legacy', 'role': 'transportista'},
        ],
        asignaciones: asignaciones,
      );

      expect(enriquecidos.single['id_linea'], 11);
    },
  );

  test('enriquecerUsuariosConLinea agrega línea sin mutar las filas', () {
    final usuarios = [
      {'id': 'u-chofer', 'role': 'chofer'},
      {'id': 'u-cliente', 'role': 'cliente'},
    ];
    final asignaciones = asignacionesLineaPorUsuario(
      personas: [
        {'id_persona': 1, 'id_usuario': 'u-chofer'},
      ],
      choferes: [
        {'id_chofer': 10, 'id_persona': 1, 'activo': true},
      ],
      controles: const [],
      vehiculos: [
        {'id_vehiculo': 30, 'id_chofer': 10, 'id_linea': 11, 'activo': true},
      ],
      lineas: lineasDePrueba(),
    );

    final resultado = enriquecerUsuariosConLinea(
      usuarios: usuarios,
      asignaciones: asignaciones,
    );

    expect(resultado.first['id_linea'], 11);
    expect(resultado.last['id_linea'], isNull);
    expect(usuarios.first.containsKey('id_linea'), isFalse);
  });

  test('filtrarUsuariosPorLinea sin filtro devuelve todos', () {
    final usuarios = [
      {'id': '1', 'role': 'chofer', 'id_linea': 11},
      {'id': '2', 'role': 'cliente', 'id_linea': 11},
    ];

    expect(filtrarUsuariosPorLinea(usuarios, null), hasLength(2));
  });

  test('filtrarUsuariosPorLinea conserva clientes sin importar la línea', () {
    final usuarios = [
      {'id': '1', 'role': 'chofer', 'id_linea': 11},
      {'id': '2', 'role': 'control', 'id_linea': 22},
      {'id': '3', 'role': 'cliente', 'id_linea': 11},
      {'id': '4', 'role': 'chofer', 'id_linea': '11'},
    ];

    final filtrados = filtrarUsuariosPorLinea(usuarios, 11);

    expect(filtrados.map((u) => u['id']).toList(), <String>['1', '3', '4']);
  });

  test('filtrarUsuariosPorRol respeta roles heredados', () {
    final usuarios = [
      {'id': '1', 'role': 'chofer'},
      {'id': '2', 'role': 'transportista'},
      {'id': '3', 'role': 'control'},
    ];

    final filtrados = filtrarUsuariosPorRol(usuarios, AppRole.chofer);

    expect(filtrados.map((u) => u['id']).toList(), <String>['1', '2']);
  });

  test('aplicarFiltrosUsuarios combina rol y línea para chofer y control', () {
    final usuarios = [
      {'id': '1', 'role': 'chofer', 'id_linea': 11},
      {'id': '2', 'role': 'chofer', 'id_linea': 22},
      {'id': '3', 'role': 'control', 'id_linea': 11},
      {'id': '4', 'role': 'control', 'id_linea': 22},
      {'id': '5', 'role': 'cliente'},
    ];

    final choferes = aplicarFiltrosUsuarios(
      usuarios: usuarios,
      rol: AppRole.chofer,
      idLinea: 11,
    );
    final controles = aplicarFiltrosUsuarios(
      usuarios: usuarios,
      rol: AppRole.control,
      idLinea: 11,
    );

    expect(choferes.map((u) => u['id']).toList(), <String>['1']);
    expect(controles.map((u) => u['id']).toList(), <String>['3']);
  });

  test('aplicarFiltrosUsuarios aplica línea a roles heredados', () {
    final usuarios = [
      {'id': '1', 'role': 'transportista', 'id_linea': 11},
      {'id': '2', 'role': 'transportista', 'id_linea': 22},
      {'id': '3', 'role': 'cliente'},
    ];

    final filtrados = aplicarFiltrosUsuarios(
      usuarios: usuarios,
      rol: AppRole.chofer,
      idLinea: 11,
    );

    expect(filtrados.map((u) => u['id']).toList(), <String>['1']);
  });

  test('aplicarFiltrosUsuarios ignora la línea cuando el rol es cliente', () {
    final usuarios = [
      {'id': '1', 'role': 'cliente'},
      {'id': '2', 'role': 'cliente'},
      {'id': '3', 'role': 'chofer', 'id_linea': 11},
    ];

    final filtrados = aplicarFiltrosUsuarios(
      usuarios: usuarios,
      rol: AppRole.cliente,
      idLinea: 22,
    );

    expect(filtrados.map((u) => u['id']).toList(), <String>['1', '2']);
  });

  test(
    'aplicarFiltrosUsuarios sin rol muestra choferes de la línea y clientes',
    () {
      final usuarios = [
        {'id': '1', 'role': 'chofer', 'id_linea': 11},
        {'id': '2', 'role': 'chofer', 'id_linea': 22},
        {'id': '3', 'role': 'control', 'id_linea': 11},
        {'id': '4', 'role': 'cliente'},
      ];

      final filtrados = aplicarFiltrosUsuarios(
        usuarios: usuarios,
        rol: null,
        idLinea: 11,
      );

      expect(filtrados.map((u) => u['id']).toList(), <String>['1', '3', '4']);
    },
  );

  test('usuariosRequierenLinea considera solo el rol filtrado', () {
    final usuarios = [
      {'id': '1', 'role': 'chofer'},
      {'id': '2', 'role': 'cliente'},
    ];

    expect(usuariosRequierenLinea(usuarios), isTrue);
    expect(usuariosRequierenLinea(usuarios, rol: AppRole.cliente), isFalse);
    expect(usuariosRequierenLinea(usuarios, rol: AppRole.chofer), isTrue);
    expect(
      usuariosRequierenLinea([
        {'id': '3', 'role': 'cliente'},
      ]),
      isFalse,
    );
  });

  test(
    'usuariosFiltradosPorDatosDeLinea aplica rol y línea a filas simuladas',
    () {
      final resultado = usuariosFiltradosPorDatosDeLinea(
        usuarios: [
          {'id': 'u-1', 'role': 'transportista'},
          {'id': 'u-2', 'role': 'chofer'},
          {'id': 'u-3', 'role': 'control'},
          {'id': 'u-4', 'role': 'cliente'},
        ],
        personas: [
          {'id_persona': 1, 'id_usuario': 'u-1'},
          {'id_persona': 2, 'id_usuario': 'u-2'},
          {'id_persona': 3, 'id_usuario': 'u-3'},
        ],
        choferes: [
          {'id_chofer': 10, 'id_persona': 1, 'activo': true},
          {'id_chofer': 11, 'id_persona': 2, 'activo': true},
        ],
        controles: [
          {'id_control': 20, 'id_persona': 3, 'id_linea': 22, 'activo': true},
        ],
        vehiculos: [
          {'id_vehiculo': 30, 'id_chofer': 10, 'id_linea': 11, 'activo': true},
          {'id_vehiculo': 31, 'id_chofer': 11, 'id_linea': 22, 'activo': true},
        ],
        lineas: lineasDePrueba(),
        rol: AppRole.chofer,
        idLinea: 11,
      );

      expect(resultado.map((u) => u['id']).toList(), <String>['u-1']);
    },
  );

  test(
    'usuariosFiltradosPorDatosDeLinea conserva clientes al cambiar línea',
    () {
      final filasBase = <String, List<Map<String, dynamic>>>{
        'personas': [
          {'id_persona': 1, 'id_usuario': 'u-1'},
          {'id_persona': 2, 'id_usuario': 'u-2'},
          {'id_persona': 3, 'id_usuario': 'u-3'},
        ],
        'choferes': [
          {'id_chofer': 10, 'id_persona': 1, 'activo': true},
          {'id_chofer': 11, 'id_persona': 2, 'activo': true},
        ],
        'controles': [
          {'id_control': 20, 'id_persona': 3, 'id_linea': 22, 'activo': true},
        ],
        'vehiculos': [
          {'id_vehiculo': 30, 'id_chofer': 10, 'id_linea': 11, 'activo': true},
          {'id_vehiculo': 31, 'id_chofer': 11, 'id_linea': 22, 'activo': true},
        ],
      };

      final conLinea11 = usuariosFiltradosPorDatosDeLinea(
        usuarios: [
          {'id': 'u-1', 'role': 'chofer'},
          {'id': 'u-2', 'role': 'chofer'},
          {'id': 'u-3', 'role': 'control'},
          {'id': 'u-4', 'role': 'cliente'},
        ],
        personas: filasBase['personas']!,
        choferes: filasBase['choferes']!,
        controles: filasBase['controles']!,
        vehiculos: filasBase['vehiculos']!,
        lineas: lineasDePrueba(),
        rol: null,
        idLinea: 11,
      );
      final conLinea22 = usuariosFiltradosPorDatosDeLinea(
        usuarios: [
          {'id': 'u-1', 'role': 'chofer'},
          {'id': 'u-2', 'role': 'chofer'},
          {'id': 'u-3', 'role': 'control'},
          {'id': 'u-4', 'role': 'cliente'},
        ],
        personas: filasBase['personas']!,
        choferes: filasBase['choferes']!,
        controles: filasBase['controles']!,
        vehiculos: filasBase['vehiculos']!,
        lineas: lineasDePrueba(),
        rol: null,
        idLinea: 22,
      );

      expect(conLinea11.map((u) => u['id']).toList(), <String>['u-1', 'u-4']);
      expect(conLinea22.map((u) => u['id']).toList(), <String>[
        'u-2',
        'u-3',
        'u-4',
      ]);
    },
  );

  test('etiquetaLineaDeUsuario respeta roles heredados', () {
    final usuario = {
      'role': 'transportista',
      'id_linea': 11,
      'nombre_linea': 'Línea 11',
    };

    expect(etiquetaLineaDeUsuario(usuario), contains('Línea 11'));
    expect(
      etiquetaLineaDeUsuario({'role': 'cliente', 'id_linea': 11}),
      isEmpty,
    );
    expect(etiquetaLineaDeUsuario({'role': 'chofer'}), isEmpty);
  });

  test('subtituloUsuarioConLinea incluye la línea del rol real', () {
    final chofer = {
      'email': 'chofer@test.com',
      'role': 'transportista',
      'id_linea': 11,
      'nombre_linea': 'Línea 11',
    };
    final cliente = {
      'email': 'cliente@test.com',
      'role': 'cliente',
      'id_linea': 11,
      'nombre_linea': 'Línea 11',
    };

    expect(
      subtituloUsuarioConLinea(chofer),
      'chofer@test.com  •  Chofer  •  Línea 11',
    );
    expect(subtituloUsuarioConLinea(cliente), 'cliente@test.com  •  Cliente');
  });

  test('usuarioCoincideConBusqueda reconoce transportista como chofer', () {
    expect(
      usuarioCoincideConBusqueda(
        fullName: 'Juan Pérez',
        email: 'juan@test.com',
        role: AppRole.chofer,
        query: 'transportista',
      ),
      isTrue,
    );
    expect(
      usuarioCoincideConBusqueda(
        fullName: 'Juan Pérez',
        email: 'juan@test.com',
        role: AppRole.chofer,
        query: 'chofer',
      ),
      isTrue,
    );
    expect(
      usuarioCoincideConBusqueda(
        fullName: 'Ana López',
        email: 'ana@test.com',
        role: AppRole.control,
        query: 'transportista',
      ),
      isFalse,
    );
    expect(
      usuarioCoincideConBusqueda(
        fullName: 'Juan Pérez',
        email: 'juan@test.com',
        role: AppRole.chofer,
        query: '   ',
      ),
      isTrue,
    );
  });

  test('roleFromString conserva la compatibilidad con transportista', () {
    expect(roleFromString('transportista'), AppRole.chofer);
  });

  test('descripcionFiltrosUsuarios describe los filtros activos', () {
    expect(descripcionFiltrosUsuarios(), 'Sin filtros activos');
    expect(descripcionFiltrosUsuarios(rol: AppRole.chofer), 'Rol: Chofer');
    expect(
      descripcionFiltrosUsuarios(
        idLinea: 97,
        nombresLineas: {97: 'MiniBus 16'},
      ),
      'Línea: MiniBus 16',
    );
    expect(
      descripcionFiltrosUsuarios(
        rol: AppRole.control,
        idLinea: 7,
        nombresLineas: {7: 'MiniBus 270'},
      ),
      'Rol: Control  •  Línea: MiniBus 270',
    );
    expect(
      descripcionFiltrosUsuarios(
        rol: AppRole.cliente,
        idLinea: 7,
        nombresLineas: {7: 'MiniBus 270'},
      ),
      'Rol: Cliente  •  Línea: MiniBus 270 (no aplica a clientes)',
    );
  });

  test('mensajeSinUsuarios distingue si hay filtros activos', () {
    expect(mensajeSinUsuarios(hayFiltros: false), 'No se encontraron usuarios');
    expect(
      mensajeSinUsuarios(hayFiltros: true),
      'No se encontraron usuarios con los filtros seleccionados',
    );
  });
}
