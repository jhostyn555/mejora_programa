import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/parada.dart';

void main() {
  group('validarParadas', () {
    test('exige al menos una parada', () {
      expect(validarParadas(const []), 'Debe registrar al menos una parada');
    });

    test('acepta una o mas paradas', () {
      const paradas = [
        ParadaInput(nombre: 'Parada 1', latitud: -17.3, longitud: -66.1),
        ParadaInput(nombre: 'Parada 2', latitud: -17.4, longitud: -66.2),
      ];
      expect(validarParadas(paradas), isNull);
    });
  });

  group('validarTextoParada', () {
    test('devuelve null cuando todos los campos son validos', () {
      expect(
        validarTextoParada(
          nombre: '  Parada Central  ',
          latitud: '-17,3895',
          longitud: '-66,1568',
        ),
        isNull,
      );
    });

    test('exige nombre', () {
      expect(
        validarTextoParada(
          nombre: '   ',
          latitud: '-17.3895',
          longitud: '-66.1568',
        ),
        'El nombre de la parada es obligatorio',
      );
    });

    test('exige coordenadas validas', () {
      expect(
        validarTextoParada(nombre: 'Parada', latitud: '', longitud: '-66.1568'),
        isNotNull,
      );
      expect(
        validarTextoParada(
          nombre: 'Parada',
          latitud: '91',
          longitud: '-66.1568',
        ),
        isNotNull,
      );
    });
  });

  group('paradaVacia', () {
    test('detecta una fila sin datos', () {
      expect(paradaVacia(nombre: ' ', latitud: '', longitud: '  '), isTrue);
    });

    test('no descarta filas con algun dato', () {
      expect(paradaVacia(nombre: 'Parada', latitud: '', longitud: ''), isFalse);
      expect(paradaVacia(nombre: '', latitud: '-17.3', longitud: ''), isFalse);
    });
  });

  group('ParadaInput.toRow', () {
    test('serializa con el orden indicado', () {
      const parada = ParadaInput(
        nombre: '  Parada A  ',
        latitud: -17.3895,
        longitud: -66.1568,
      );
      expect(parada.toRow(idLinea: 8, orden: 4), {
        'id_linea': 8,
        'nombre': 'Parada A',
        'latitud': -17.3895,
        'longitud': -66.1568,
        'orden': 4,
      });
    });
  });

  group('paradasFromRows', () {
    test('ordena por orden y convierte coordenadas enteras a double', () {
      final paradas = paradasFromRows([
        {'nombre': 'Segunda', 'latitud': -17, 'longitud': -66, 'orden': 2},
        {'nombre': 'Primera', 'latitud': -17.1, 'longitud': -66.1, 'orden': 1},
      ]);

      expect(paradas.map((p) => p.nombre), ['Primera', 'Segunda']);
      expect(paradas.first.latitud, isA<double>());
      expect(paradas.first.latitud, -17.1);
      expect(paradas.last.longitud, isA<double>());
      expect(paradas.last.longitud, -66);
    });
  });
}
