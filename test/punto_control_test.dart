import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/punto_control.dart';

void main() {
  group('parseCoordenada', () {
    test('acepta decimal con coma y espacios', () {
      expect(parseCoordenada(' -17,3895 '), -17.3895);
    });

    test('acepta decimal con punto y signo', () {
      expect(parseCoordenada('-66.1568'), -66.1568);
    });

    test('devuelve null para texto vacio o no numerico', () {
      expect(parseCoordenada(''), isNull);
      expect(parseCoordenada('abc'), isNull);
    });
  });

  group('esRangoCoordenadas', () {
    test('acepta los limites WGS84', () {
      expect(esRangoCoordenadas(-90, -180), isTrue);
      expect(esRangoCoordenadas(90, 180), isTrue);
    });

    test('rechaza valores fuera de rango', () {
      expect(esRangoCoordenadas(90.1, 0), isFalse);
      expect(esRangoCoordenadas(-90.1, 0), isFalse);
      expect(esRangoCoordenadas(0, 180.1), isFalse);
      expect(esRangoCoordenadas(0, -180.1), isFalse);
    });

    test('rechaza coordenadas faltantes', () {
      expect(esRangoCoordenadas(null, 0), isFalse);
      expect(esRangoCoordenadas(0, null), isFalse);
    });

    test('rechaza NaN e infinito', () {
      expect(esRangoCoordenadas(double.nan, 0), isFalse);
      expect(esRangoCoordenadas(0, double.infinity), isFalse);
    });
  });

  group('coordenadaTextoValida', () {
    test('acepta texto vacio y coordenadas numericas', () {
      expect(coordenadaTextoValida(''), isTrue);
      expect(coordenadaTextoValida(' -17,3895 '), isTrue);
    });

    test('rechaza texto no numerico y NaN', () {
      expect(coordenadaTextoValida('abc'), isFalse);
      expect(coordenadaTextoValida('NaN'), isFalse);
    });
  });

  group('validarTextoPuntoControl', () {
    PuntoControlInput? validar({
      String nombre = 'Plaza',
      String latitud = '-17.3895',
      String longitud = '-66.1568',
    }) {
      final error = validarTextoPuntoControl(
        nombre: nombre,
        latitud: latitud,
        longitud: longitud,
      );
      if (error == null) {
        return PuntoControlInput(
          nombre: nombre.trim(),
          latitud: parseCoordenada(latitud)!,
          longitud: parseCoordenada(longitud)!,
        );
      }
      return null;
    }

    test('devuelve null cuando todos los campos son validos', () {
      expect(
        validarTextoPuntoControl(
          nombre: 'Plaza 14 de Septiembre',
          latitud: '-17,3895',
          longitud: '-66,1568',
        ),
        isNull,
      );
    });

    test('exige nombre', () {
      expect(
        validarTextoPuntoControl(
          nombre: '   ',
          latitud: '-17.3895',
          longitud: '-66.1568',
        ),
        'El nombre del punto de control es obligatorio',
      );
      expect(validar(nombre: '   '), isNull);
    });

    test('exige latitud y longitud', () {
      expect(
        validarTextoPuntoControl(
          nombre: 'Plaza',
          latitud: '',
          longitud: '-66.1568',
        ),
        isNotNull,
      );
      expect(
        validarTextoPuntoControl(
          nombre: 'Plaza',
          latitud: '-17.3895',
          longitud: '',
        ),
        isNotNull,
      );
    });

    test('rechaza coordenadas fuera de rango', () {
      expect(
        validarTextoPuntoControl(
          nombre: 'Plaza',
          latitud: '91',
          longitud: '-66.1568',
        ),
        isNotNull,
      );
      expect(validar(latitud: '91'), isNull);
    });
  });

  group('validarPuntosControl', () {
    test('permite no registrar puntos de control', () {
      expect(validarPuntosControl(const []), isNull);
    });

    test('acepta uno o mas puntos validos', () {
      const puntos = [
        PuntoControlInput(nombre: 'Control 1', latitud: -17.3, longitud: -66.1),
        PuntoControlInput(nombre: 'Control 2', latitud: -17.4, longitud: -66.2),
      ];
      expect(validarPuntosControl(puntos), isNull);
    });
  });

  group('validarUbicacionRuta', () {
    test('exige el nombre del origen', () {
      expect(
        validarUbicacionRuta(origen: '   ', destino: 'Coronilla'),
        'El punto de origen es obligatorio',
      );
    });

    test('exige el nombre del destino', () {
      expect(
        validarUbicacionRuta(origen: 'Plaza 14 de Septiembre', destino: ''),
        'El punto de destino es obligatorio',
      );
    });

    test('rechaza origen y destino iguales', () {
      expect(
        validarUbicacionRuta(origen: ' Plaza ', destino: 'plaza'),
        'El origen y el destino deben ser puntos distintos',
      );
    });

    test('acepta dos puntos distintos', () {
      expect(
        validarUbicacionRuta(
          origen: 'Plaza 14 de Septiembre',
          destino: 'Coronilla',
        ),
        isNull,
      );
    });
  });

  group('puntoControlVacio', () {
    test('detecta una fila sin datos', () {
      expect(
        puntoControlVacio(nombre: ' ', latitud: '', longitud: '  '),
        isTrue,
      );
    });

    test('no descarta filas con algun dato', () {
      expect(
        puntoControlVacio(nombre: 'Peaje', latitud: '', longitud: ''),
        isFalse,
      );
      expect(
        puntoControlVacio(nombre: '', latitud: '-17.3', longitud: ''),
        isFalse,
      );
    });
  });

  group('PuntoControlInput.toRow', () {
    test('serializa con el orden indicado', () {
      const punto = PuntoControlInput(
        nombre: '  Control A  ',
        latitud: -17.3895,
        longitud: -66.1568,
      );
      expect(punto.toRow(idLinea: 7, orden: 3), {
        'id_linea': 7,
        'nombre': 'Control A',
        'latitud': -17.3895,
        'longitud': -66.1568,
        'orden': 3,
      });
    });
  });

  group('puntosControlFromRows', () {
    test('ordena por orden y convierte coordenadas enteras a double', () {
      final puntos = puntosControlFromRows([
        {'nombre': 'Segundo', 'latitud': -17, 'longitud': -66, 'orden': 2},
        {'nombre': 'Primero', 'latitud': -17.1, 'longitud': -66.1, 'orden': 1},
      ]);

      expect(puntos.map((p) => p.nombre), ['Primero', 'Segundo']);
      expect(puntos.first.latitud, isA<double>());
      expect(puntos.first.latitud, -17.1);
      expect(puntos.last.longitud, isA<double>());
      expect(puntos.last.longitud, -66);
    });
  });
}
