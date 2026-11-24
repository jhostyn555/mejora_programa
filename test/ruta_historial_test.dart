import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/ruta_historial.dart';

void main() {
  test('nombreRutaPrincipal replica left(nombre || sufijo, 100)', () {
    expect(
      nombreRutaPrincipal('MiniBus 270'),
      'MiniBus 270 - Ruta ida/vuelta',
    );

    final largo = nombreRutaPrincipal('L' * 120);
    expect(largo.length, 100);
    expect(largo, 'L' * 100);
  });

  test('clasifica principal, alterna y otras', () {
    expect(
      clasificarRutaAdmin('MiniBus 270 - Ruta ida/vuelta', 'MiniBus 270'),
      TipoRutaAdmin.principal,
    );
    expect(
      clasificarRutaAdmin('MiniBus 270', 'MiniBus 270'),
      TipoRutaAdmin.alterna,
    );
    expect(
      clasificarRutaAdmin('Ruta Norte-Sur', 'MiniBus 270'),
      TipoRutaAdmin.otra,
    );
  });

  test('agrupa solo líneas con alternas y ordena principal primero', () {
    final lineas = [
      {'id_linea': 117, 'nombre_linea': 'MiniBus 270'},
      {'id_linea': 281, 'nombre_linea': 'MiniBus 281'},
    ];
    final rutas = [
      {
        'id_ruta': 12,
        'id_linea': 117,
        'nombre_ruta': 'Ruta Norte-Sur',
        'descripcion_trazado': 'otra',
        'activo': true,
      },
      {
        'id_ruta': 10,
        'id_linea': 117,
        'nombre_ruta': 'MiniBus 270',
        'descripcion_trazado': 'alterna',
        'activo': true,
      },
      {
        'id_ruta': 11,
        'id_linea': 117,
        'nombre_ruta': 'MiniBus 270 - Ruta ida/vuelta',
        'descripcion_trazado': 'principal',
        'activo': true,
      },
      {
        'id_ruta': 20,
        'id_linea': 281,
        'nombre_ruta': 'MiniBus 281 - Ruta ida/vuelta',
        'descripcion_trazado': 'principal',
        'activo': true,
      },
    ];

    final agrupadas = agruparLineasConRutasAlternas(
      lineas: lineas,
      rutas: rutas,
    );

    expect(agrupadas, hasLength(1));
    final linea = agrupadas.single;
    expect(linea.idLinea, 117);
    expect(linea.alternas, hasLength(1));
    expect(
      linea.rutas.map((r) => r.tipo).toList(),
      [
        TipoRutaAdmin.principal,
        TipoRutaAdmin.alterna,
        TipoRutaAdmin.otra,
      ],
    );
    expect(linea.rutas.first.esSecundaria, isFalse);
    expect(linea.rutas.last.esSecundaria, isTrue);
  });
}
