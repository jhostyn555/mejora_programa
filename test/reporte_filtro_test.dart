import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/reporte_filtro.dart';

void main() {
  final filas = <Map<String, dynamic>>[
    {
      'nombre': 'Ana Chofer',
      'ci': '12345678',
      'lineas': 'Línea 130',
      'ids_lineas': <int>[8],
      'monto_multas': 150.5,
    },
    {
      'nombre': 'Beto Control',
      'ci': '87654321',
      'lineas': 'Línea 270',
      'ids_lineas': <int>[7],
      'monto_multas': 0,
    },
  ];

  test('sin consulta devuelve todas las filas', () {
    expect(filtrarReportes(filas), hasLength(2));
  });

  test('filtra por nombre sin distinguir mayúsculas', () {
    final resultado = filtrarReportes(filas, consulta: 'ana');
    expect(resultado, hasLength(1));
    expect(resultado.single['nombre'], 'Ana Chofer');
  });

  test('filtra por carnet', () {
    final resultado = filtrarReportes(filas, consulta: '8765');
    expect(resultado, hasLength(1));
    expect(resultado.single['ci'], '87654321');
  });

  test('filtra por precio de multa', () {
    final resultado = filtrarReportes(filas, consulta: '150.50');
    expect(resultado, hasLength(1));
    expect(resultado.single['nombre'], 'Ana Chofer');
  });

  test('filtra por línea', () {
    final resultado = filtrarReportes(filas, consulta: 'línea 270');
    expect(resultado, hasLength(1));
    expect(resultado.single['nombre'], 'Beto Control');
  });

  test('filtra por id de línea seleccionada', () {
    final resultado = filtrarReportes(filas, idLinea: 8);
    expect(resultado, hasLength(1));
    expect(resultado.single['nombre'], 'Ana Chofer');
  });

  test('combina búsqueda de texto y línea', () {
    expect(filtrarReportes(filas, consulta: 'ana', idLinea: 8), hasLength(1));
    expect(filtrarReportes(filas, consulta: 'ana', idLinea: 7), isEmpty);
  });

  test('devuelve lista vacía cuando no hay coincidencias', () {
    expect(filtrarReportes(filas, consulta: 'inexistente'), isEmpty);
  });
}
