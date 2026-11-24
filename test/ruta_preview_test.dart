import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/parada.dart';
import 'package:trufi/admin/punto_control.dart';
import 'package:trufi/admin/ruta_preview.dart';

void main() {
  RutaPreview parametros({List<ParadaInput>? paradas}) {
    return construirRutaPreview(
      nombreLinea: 'MiniBus 270',
      origenNombre: 'Plaza Tarija',
      destinoNombre: 'Avenida Pantaleón Dalence',
      latitudOrigen: -17.3734399,
      longitudOrigen: -66.143066,
      latitudDestino: -17.391853,
      longitudDestino: -66.2194095,
      paradas:
          paradas ??
          const [
            ParadaInput(nombre: 'Parada A', latitud: -17.38, longitud: -66.16),
            ParadaInput(nombre: 'Parada B', latitud: -17.39, longitud: -66.20),
          ],
    );
  }

  group('validarRutaPreview', () {
    test('exige nombre de linea', () {
      final preview = parametros();
      expect(
        validarRutaPreview(
          nombreLinea: '   ',
          origenNombre: preview.origenNombre,
          destinoNombre: preview.destinoNombre,
          paradas: preview.paradas,
        ),
        'El nombre de la línea es obligatorio',
      );
    });

    test('exige punto de ida y de vuelta', () {
      final preview = parametros();
      expect(
        validarRutaPreview(
          nombreLinea: preview.nombreLinea,
          origenNombre: '  ',
          destinoNombre: preview.destinoNombre,
          paradas: preview.paradas,
        ),
        'Debe registrar el punto de ida y el de vuelta',
      );
      expect(
        validarRutaPreview(
          nombreLinea: preview.nombreLinea,
          origenNombre: preview.origenNombre,
          destinoNombre: ' ',
          paradas: preview.paradas,
        ),
        'Debe registrar el punto de ida y el de vuelta',
      );
    });

    test('exige al menos una parada', () {
      expect(
        validarRutaPreview(
          nombreLinea: 'MiniBus 270',
          origenNombre: 'Plaza Tarija',
          destinoNombre: 'Avenida Pantaleón Dalence',
          paradas: const [],
        ),
        'Debe registrar al menos una parada',
      );
    });

    test('rechaza nombres que no caben en nombre_ruta', () {
      final preview = parametros();
      final nombreLargo = 'L' * 83;
      expect(
        validarRutaPreview(
          nombreLinea: nombreLargo,
          origenNombre: preview.origenNombre,
          destinoNombre: preview.destinoNombre,
          paradas: preview.paradas,
        ),
        'El nombre de la línea no puede superar 82 caracteres',
      );
    });

    test('permite nombres de hasta 100 caracteres en rutas alternas', () {
      final preview = parametros();
      expect(
        validarRutaPreview(
          nombreLinea: 'L' * 90,
          origenNombre: preview.origenNombre,
          destinoNombre: preview.destinoNombre,
          paradas: preview.paradas,
          maxNombreLinea: 100,
        ),
        isNull,
      );
    });

    test('acepta datos completos', () {
      final preview = parametros();
      expect(
        validarRutaPreview(
          nombreLinea: preview.nombreLinea,
          origenNombre: preview.origenNombre,
          destinoNombre: preview.destinoNombre,
          paradas: preview.paradas,
        ),
        isNull,
      );
    });
  });

  group('construirRutaPreview', () {
    test('une ida con origen, paradas y destino', () {
      final preview = parametros();
      expect(preventiva(preview.ida), [
        'origen:Plaza Tarija',
        'parada:Parada A',
        'parada:Parada B',
        'destino:Avenida Pantaleón Dalence',
      ]);
    });

    test('une vuelta con destino, paradas invertidas y origen', () {
      final preview = parametros();
      expect(preventiva(preview.vuelta), [
        'destino:Avenida Pantaleón Dalence',
        'parada:Parada B',
        'parada:Parada A',
        'origen:Plaza Tarija',
      ]);
    });

    test('la descripcion muestra ambos sentidos', () {
      final descripcion = parametros().descripcionTrazado;
      expect(
        descripcion,
        'Ida: Plaza Tarija → Parada A → Parada B → '
        'Avenida Pantaleón Dalence | Vuelta: Avenida Pantaleón Dalence → '
        'Parada B → Parada A → Plaza Tarija',
      );
    });

    test('ida y vuelta son inmutables', () {
      final preview = parametros();
      final punto = preview.ida.first;
      expect(() => preview.ida.add(punto), throwsUnsupportedError);
      expect(() => preview.vuelta.add(punto), throwsUnsupportedError);
    });

    test('respeta nombreRuta explícito sin el sufijo por defecto', () {
      final preview = construirRutaPreview(
        nombreLinea: 'MiniBus 270',
        nombreRuta: 'MiniBus 270',
        origenNombre: 'Plaza Tarija',
        destinoNombre: 'Avenida Pantaleón Dalence',
        paradas: const [
          ParadaInput(nombre: 'Parada A', latitud: -17.38, longitud: -66.16),
        ],
      );

      expect(preview.nombreRuta, 'MiniBus 270');
    });

    test('ubica los puntos de control entre paradas y destino', () {
      final preview = construirRutaPreview(
        nombreLinea: 'MiniBus 270',
        nombreRuta: 'MiniBus 270',
        origenNombre: 'Plaza Tarija',
        destinoNombre: 'Avenida Pantaleón Dalence',
        paradas: const [
          ParadaInput(nombre: 'Parada A', latitud: -17.38, longitud: -66.16),
        ],
        puntosControl: const [
          PuntoControlInput(
            nombre: 'Control Alterno',
            latitud: -17.385,
            longitud: -66.17,
          ),
        ],
      );

      expect(preventiva(preview.ida), [
        'origen:Plaza Tarija',
        'parada:Parada A',
        'control:Control Alterno',
        'destino:Avenida Pantaleón Dalence',
      ]);
      expect(preventiva(preview.vuelta), [
        'destino:Avenida Pantaleón Dalence',
        'control:Control Alterno',
        'parada:Parada A',
        'origen:Plaza Tarija',
      ]);
    });

    test('conserva la descripción capturada en descripcionTrazado', () {
      final preview = construirRutaPreview(
        nombreLinea: 'MiniBus 270',
        nombreRuta: 'MiniBus 270',
        origenNombre: 'Plaza Tarija',
        destinoNombre: 'Avenida Pantaleón Dalence',
        descripcion: 'Desvío por bloqueo',
        paradas: const [
          ParadaInput(nombre: 'Parada A', latitud: -17.38, longitud: -66.16),
        ],
      );

      expect(
        preview.descripcionTrazado,
        startsWith('Desvío por bloqueo | Ida:'),
      );
    });
  });

  group('RutaPreview.toRows', () {
    test('serializa puntos de ida y vuelta con su orden', () {
      final rows = parametros().toRows(idRuta: 12, idLinea: 34);
      expect(rows.length, 8);
      expect(rows.first, {
        'id_ruta': 12,
        'id_linea': 34,
        'sentido': 'ida',
        'orden': 1,
        'punto_tipo': 'origen',
        'nombre': 'Plaza Tarija',
        'latitud': -17.3734399,
        'longitud': -66.143066,
      });
      expect(rows[3]['sentido'], 'ida');
      expect(rows[3]['punto_tipo'], 'destino');
      expect(rows[4]['sentido'], 'vuelta');
      expect(rows[4]['punto_tipo'], 'destino');
      expect(rows.last['nombre'], 'Plaza Tarija');
      expect(rows.last['orden'], 4);
    });

    test(
      'serializa puntos de control con punto_tipo control y orden continuo',
      () {
        final preview = construirRutaPreview(
          nombreLinea: 'MiniBus 270',
          nombreRuta: 'MiniBus 270',
          origenNombre: 'Plaza Tarija',
          destinoNombre: 'Avenida Pantaleón Dalence',
          paradas: const [
            ParadaInput(nombre: 'Parada A', latitud: -17.38, longitud: -66.16),
          ],
          puntosControl: const [
            PuntoControlInput(
              nombre: 'Control Alterno',
              latitud: -17.385,
              longitud: -66.17,
            ),
          ],
        );

        final rows = preview.toRows(idRuta: 12, idLinea: 34);

        expect(rows.length, 8);
        expect(rows[2]['punto_tipo'], 'control');
        expect(rows[2]['nombre'], 'Control Alterno');
        expect(rows[2]['orden'], 3);
        expect(rows[5]['punto_tipo'], 'control');
        expect(rows[5]['sentido'], 'vuelta');
        expect(rows[5]['orden'], 2);
      },
    );

    test('toRows conserva los puntos crudos cuando el trazado no cambió', () {
      final base = parametros();
      final crudos = [
        {
          'id_ruta': 99,
          'sentido': 'ida',
          'orden': 7,
          'punto_tipo': 'control',
          'nombre': 'Control Original',
          'latitud': -17.385,
          'longitud': -66.19,
        },
      ];
      final preview = RutaPreview(
        nombreLinea: base.nombreLinea,
        nombreRuta: base.nombreRuta,
        origenNombre: base.origenNombre,
        destinoNombre: base.destinoNombre,
        paradas: base.paradas,
        ida: base.ida,
        vuelta: base.vuelta,
        descripcionTrazado: base.descripcionTrazado,
        puntosCrudos: crudos,
      );

      final rows = preview.toRows(idRuta: 12, idLinea: 34);

      expect(rows, [
        {
          'id_ruta': 12,
          'id_linea': 34,
          'sentido': 'ida',
          'orden': 7,
          'punto_tipo': 'control',
          'nombre': 'Control Original',
          'latitud': -17.385,
          'longitud': -66.19,
        },
      ]);
    });
  });
}

List<String> preventiva(List<RutaPunto> puntos) =>
    puntos.map((p) => '${p.tipo.name}:${p.nombre}').toList();
