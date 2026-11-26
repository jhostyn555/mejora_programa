import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/cliente/ruta_pago_datos.dart';

void main() {
  test('construye resumen de ruta con distancia, paradas y modo', () {
    final detalle = construirRutaPagoDetalle(
      linea: const {
        'nombre_linea': 'Línea 1',
        'origen_nombre': 'Terminal',
        'destino_nombre': 'Parque',
      },
      ruta: const {'nombre_ruta': 'Línea 1 - Ruta ida/vuelta'},
      puntos: const [
        {
          'sentido': 'ida',
          'orden': 1,
          'punto_tipo': 'origen',
          'nombre': 'Terminal',
          'latitud': -17.4,
          'longitud': -66.2,
        },
        {
          'sentido': 'ida',
          'orden': 2,
          'punto_tipo': 'parada',
          'nombre': 'Parada A',
          'latitud': -17.41,
          'longitud': -66.21,
        },
        {
          'sentido': 'ida',
          'orden': 3,
          'punto_tipo': 'destino',
          'nombre': 'Parque',
          'latitud': -17.42,
          'longitud': -66.22,
        },
        {
          'sentido': 'vuelta',
          'orden': 1,
          'punto_tipo': 'destino',
          'nombre': 'Parque',
          'latitud': -17.42,
          'longitud': -66.22,
        },
        {
          'sentido': 'vuelta',
          'orden': 2,
          'punto_tipo': 'origen',
          'nombre': 'Terminal',
          'latitud': -17.4,
          'longitud': -66.2,
        },
      ],
    );

    expect(detalle, isNotNull);
    expect(detalle!.nombreLinea, 'Línea 1');
    expect(detalle.origen, 'Terminal');
    expect(detalle.destino, 'Parque');
    expect(detalle.modo, 'Ida y vuelta');
    expect(detalle.paradas, ['Parada A']);
    expect(detalle.puntosTrazado, hasLength(3));
    expect(detalle.distanciaKm, greaterThan(0));
    expect(detalle.distanciaTexto, contains('km'));
  });

  test('usa paradas de la línea cuando la ruta no tiene puntos', () {
    final detalle = construirRutaPagoDetalle(
      linea: const {
        'nombre_linea': 'Línea 2',
        'origen_nombre': 'Central',
        'destino_nombre': 'Plaza',
      },
      paradas: const [
        {'nombre': 'Parada B', 'latitud': -17.5, 'longitud': -66.3, 'orden': 1},
      ],
    );

    expect(detalle, isNotNull);
    expect(detalle!.modo, 'Ruta');
    expect(detalle.paradas, ['Parada B']);
    expect(detalle.puntosTrazado, hasLength(1));
  });

  test('ignora coordenadas incompletas o fuera de rango', () {
    final detalle = construirRutaPagoDetalle(
      linea: const {'nombre_linea': 'Línea 3'},
      puntos: const [
        {
          'sentido': 'ida',
          'orden': 1,
          'punto_tipo': 'origen',
          'nombre': 'A',
          'latitud': 100,
          'longitud': -66.2,
        },
        {
          'sentido': 'ida',
          'orden': 2,
          'punto_tipo': 'destino',
          'nombre': 'B',
          'latitud': -17.4,
        },
      ],
    );

    expect(detalle, isNotNull);
    expect(detalle!.puntosTrazado, isEmpty);
    expect(detalle.distanciaTexto, '0,0 km');
  });
}
