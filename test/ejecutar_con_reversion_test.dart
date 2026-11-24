import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/admin_service.dart';

void main() {
  test('ejecuta sin revertir cuando termina bien', () async {
    final revertidos = <String>[];

    final resultado = await ejecutarConReversion<int>(
      ejecutar: () async => 7,
      revertir: [
        () async {
          revertidos.add('linea');
        },
      ],
    );

    expect(resultado, 7);
    expect(revertidos, isEmpty);
  });

  test('revierte en orden inverso y conserva el error original', () async {
    final revertidos = <String>[];
    final error = StateError('fallo principal');
    Object? capturado;

    try {
      await ejecutarConReversion<void>(
        ejecutar: () async {
          revertidos.add('ejecutar');
          throw error;
        },
        revertir: [
          () async {
            revertidos.add('linea');
          },
          () async {
            revertidos.add('puntos');
            throw StateError('fallo al restaurar');
          },
          () async {
            revertidos.add('paradas');
          },
        ],
      );
    } catch (e) {
      capturado = e;
    }

    expect(capturado, same(error));
    expect(revertidos, ['ejecutar', 'paradas', 'puntos', 'linea']);
  });
}
