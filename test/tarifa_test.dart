import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/control/tarifas_linea/tarifa_linea_modelo.dart';

void main() {
  group('TarifaGlobal.fromRow', () {
    test('convierte una fila de Supabase con fecha ISO y monto decimal', () {
      final tarifa = TarifaGlobal.fromRow({
        'id_tarifa': 1,
        'id': 1,
        'tipo': 'Normal',
        'monto': 3.5,
        'descripcion': 'Tarifa general',
        'activo': true,
        'updated_at': '2026-01-02T03:04:05Z',
        'updatedAt': '2026-01-02T03:04:05Z',
      });

      expect(tarifa.id, 1);
      expect(tarifa.tipo, 'Normal');
      expect(tarifa.monto, 3.5);
      expect(tarifa.descripcion, 'Tarifa general');
      expect(tarifa.activo, isTrue);
      expect(tarifa.updatedAt, '2026-01-02T03:04:05Z');
    });

    test('acepta monto entero, tarifa inactiva y sin fecha', () {
      final tarifa = TarifaGlobal.fromRow({
        'id_tarifa': 2,
        'tipo': 'Estudiante',
        'monto': 5,
        'descripcion': '',
        'activo': false,
        'updated_at': null,
      });

      expect(tarifa.id, 2);
      expect(tarifa.monto, 5.0);
      expect(tarifa.activo, isFalse);
      expect(tarifa.updatedAt, '');
    });
  });

  group('validarTipoTarifa', () {
    test('acepta un tipo válido de 40 caracteres o menos', () {
      expect(validarTipoTarifa('Normal'), isNull);
      expect(validarTipoTarifa('  Estudiante  '), isNull);
      expect(validarTipoTarifa('x' * 40), isNull);
    });

    test('rechaza tipo ausente, vacío o solo espacios', () {
      expect(validarTipoTarifa(null), 'Escribe el tipo de tarifa');
      expect(validarTipoTarifa(''), 'Escribe el tipo de tarifa');
      expect(validarTipoTarifa('   '), 'Escribe el tipo de tarifa');
    });

    test('rechaza tipo con más de 40 caracteres', () {
      expect(
        validarTipoTarifa('x' * 41),
        'El tipo no puede superar 40 caracteres',
      );
    });
  });

  group('validarMontoTarifa', () {
    test('acepta montos válidos con punto o coma decimal', () {
      expect(validarMontoTarifa('0'), isNull);
      expect(validarMontoTarifa('3.50'), isNull);
      expect(validarMontoTarifa('3,50'), isNull);
      expect(validarMontoTarifa(' 3,5 '), isNull);
    });

    test('rechaza monto ausente o vacío', () {
      expect(validarMontoTarifa(null), 'Escribe el monto');
      expect(validarMontoTarifa(''), 'Escribe el monto');
      expect(validarMontoTarifa('  '), 'Escribe el monto');
    });

    test('rechaza montos que no son números', () {
      expect(validarMontoTarifa('abc'), 'El monto debe ser un número válido');
      expect(
        validarMontoTarifa('1,2,3'),
        'El monto debe ser un número válido',
      );
    });

    test('rechaza montos negativos', () {
      expect(validarMontoTarifa('-1'), 'El monto no puede ser negativo');
      expect(validarMontoTarifa('-0,01'), 'El monto no puede ser negativo');
    });

    test('rechaza más de dos decimales', () {
      expect(
        validarMontoTarifa('1.234'),
        'El monto debe tener máximo 2 decimales',
      );
      expect(
        validarMontoTarifa('1,999'),
        'El monto debe tener máximo 2 decimales',
      );
    });
  });

  group('validarDescripcionTarifa', () {
    test('acepta descripción ausente, vacía o de 200 caracteres', () {
      expect(validarDescripcionTarifa(null), isNull);
      expect(validarDescripcionTarifa(''), isNull);
      expect(validarDescripcionTarifa('a' * 200), isNull);
    });

    test('rechaza descripción con más de 200 caracteres', () {
      expect(
        validarDescripcionTarifa('a' * 201),
        'La descripción no puede superar 200 caracteres',
      );
    });
  });

  group('parseMontoTarifa', () {
    test('convierte coma decimal, punto decimal y espacios', () {
      expect(parseMontoTarifa('3,50'), 3.5);
      expect(parseMontoTarifa('3.5'), 3.5);
      expect(parseMontoTarifa(' 3,50 '), 3.5);
      expect(parseMontoTarifa('0'), 0.0);
    });

    test('devuelve null para entradas vacías o no numéricas', () {
      expect(parseMontoTarifa(null), isNull);
      expect(parseMontoTarifa(''), isNull);
      expect(parseMontoTarifa('abc'), isNull);
    });
  });
}
