import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/ruta_form_datos.dart';

void main() {
  test('extrae extremos, paradas y controles del sentido ida', () {
    final filas = [
      {
        'sentido': 'vuelta',
        'orden': 1,
        'punto_tipo': 'destino',
        'nombre': 'Coronilla',
        'latitud': -17.39,
        'longitud': -66.21,
      },
      {
        'sentido': 'ida',
        'orden': 4,
        'punto_tipo': 'destino',
        'nombre': 'Coronilla',
        'latitud': -17.39,
        'longitud': -66.21,
      },
      {
        'sentido': 'ida',
        'orden': 3,
        'punto_tipo': 'control',
        'nombre': 'Control Central',
        'latitud': -17.385,
        'longitud': -66.19,
      },
      {
        'sentido': 'ida',
        'orden': 2,
        'punto_tipo': 'parada',
        'nombre': 'Parada A',
        'latitud': -17.38,
        'longitud': -66.16,
      },
      {
        'sentido': 'ida',
        'orden': 1,
        'punto_tipo': 'origen',
        'nombre': 'Plaza Tarija',
        'latitud': -17.37,
        'longitud': -66.14,
      },
    ];

    final datos = RutaFormDatos.fromRutaLinea(filas);

    expect(datos.origenNombre, 'Plaza Tarija');
    expect(datos.latitudOrigen, -17.37);
    expect(datos.longitudOrigen, -66.14);
    expect(datos.destinoNombre, 'Coronilla');
    expect(datos.latitudDestino, -17.39);
    expect(datos.longitudDestino, -66.21);
    expect(datos.paradas.map((p) => p.nombre).toList(), ['Parada A']);
    expect(
      datos.puntosControl.map((p) => p.nombre).toList(),
      ['Control Central'],
    );
    expect(datos.puntosCrudos, hasLength(5));
    expect(
      datos.puntosCrudos.any((p) => p['sentido'] == 'vuelta'),
      isTrue,
    );
  });
}
