import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/control/tarifas_linea/tarifa_linea_modelo.dart';

TarifaGlobal _global(String tipo, double monto) => TarifaGlobal(
  id: tipo.hashCode,
  tipo: tipo,
  monto: monto,
  descripcion: '',
  activo: true,
);

TarifaLineaOverride _override(
  int idLinea,
  String tipo,
  double monto,
) =>
    TarifaLineaOverride(
      idLinea: idLinea,
      tipo: tipo,
      monto: monto,
      descripcion: '',
      updatedAt: '',
    );

void main() {
  group('combinarTarifasPorLinea', () {
    test('usa los montos globales cuando no hay sobrescrituras', () {
      final efectivas = combinarTarifasPorLinea(
        globales: [_global('normal', 2.5), _global('estudiante', 1.5)],
        overrides: const [],
        idLinea: 10,
      );

      expect(efectivas.map((e) => e.tipo), ['normal', 'estudiante']);
      expect(efectivas.map((e) => e.monto), [2.5, 1.5]);
      expect(efectivas.every((e) => !e.personalizada), isTrue);
    });

    test('aplica la sobrescritura solo al tipo correspondiente', () {
      final efectivas = combinarTarifasPorLinea(
        globales: [_global('normal', 2.5), _global('estudiante', 1.5)],
        overrides: [_override(10, 'normal', 4.0)],
        idLinea: 10,
      );

      expect(efectivas.first.monto, 4.0);
      expect(efectivas.first.personalizada, isTrue);
      expect(efectivas.first.montoGlobal, 2.5);
      expect(efectivas.last.monto, 1.5);
      expect(efectivas.last.personalizada, isFalse);
    });

    test('ignora sobrescrituras de otra línea', () {
      final efectivas = combinarTarifasPorLinea(
        globales: [_global('normal', 2.5)],
        overrides: [_override(20, 'normal', 4.0)],
        idLinea: 10,
      );

      expect(efectivas.single.monto, 2.5);
      expect(efectivas.single.personalizada, isFalse);
    });

    test('no marca como personalizada una sobrescritura igual a la global', () {
      final efectivas = combinarTarifasPorLinea(
        globales: [_global('normal', 2.5)],
        overrides: [_override(10, 'normal', 2.5)],
        idLinea: 10,
      );

      expect(efectivas.single.personalizada, isFalse);
    });
  });

  group('lineasConTarifasDiferentes', () {
    final lineas = [
      const LineaTarifa(id: 10, nombre: 'Línea 10', descripcion: ''),
      const LineaTarifa(id: 20, nombre: 'Línea 20', descripcion: ''),
    ];

    test('devuelve solo las líneas con montos diferentes', () {
      final resultados = lineasConTarifasDiferentes(
        globales: [_global('normal', 2.5)],
        overrides: [_override(10, 'normal', 3.5)],
        lineas: lineas,
      );

      expect(resultados, hasLength(1));
      expect(resultados.single.linea.id, 10);
      expect(resultados.single.cambios.single.montoGlobal, 2.5);
      expect(resultados.single.cambios.single.monto, 3.5);
    });

    test('excluye sobrescrituras iguales a la tarifa global', () {
      final resultados = lineasConTarifasDiferentes(
        globales: [_global('normal', 2.5)],
        overrides: [_override(10, 'normal', 2.5)],
        lineas: lineas,
      );

      expect(resultados, isEmpty);
    });
  });

  group('validación de montos', () {
    test('parsea coma decimal y espacios', () {
      expect(parseMontoTarifaLinea(' 3,50 '), 3.5);
      expect(parseMontoTarifaLinea('2.75'), 2.75);
    });

    test('rechaza vacío, inválidos y negativos', () {
      expect(validarMontoTarifaLinea(''), isNotNull);
      expect(validarMontoTarifaLinea('abc'), isNotNull);
      expect(validarMontoTarifaLinea('-1'), contains('negativo'));
    });
  });
}
