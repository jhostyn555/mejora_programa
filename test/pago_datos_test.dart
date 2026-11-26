import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/cliente/pago_datos.dart';

void main() {
  test('los metodos de pago se serializan con valores estables', () {
    expect(metodoPagoDb(MetodoPago.qr), 'qr');
    expect(metodoPagoDb(MetodoPago.tarjeta), 'tarjeta');
    expect(metodoPagoDesdeDb('qr'), MetodoPago.qr);
    expect(metodoPagoDesdeDb('tarjeta'), MetodoPago.tarjeta);
    expect(metodoPagoDesdeDb('efectivo'), isNull);
  });

  test('el filtro de lineas ignora mayusculas y espacios', () {
    final lineas = [
      {'id_linea': 1, 'nombre_linea': 'MiniBus 270'},
      {'id_linea': 2, 'nombre_linea': 'Bus 45'},
    ];

    final resultado = filtrarLineasPorNombre(lineas, '  mini ');

    expect(resultado, hasLength(1));
    expect(resultado.first['id_linea'], 1);
  });

  test('una consulta vacia devuelve todas las lineas', () {
    final lineas = [
      {'id_linea': 1, 'nombre_linea': 'MiniBus 270'},
      {'id_linea': 2, 'nombre_linea': 'Bus 45'},
    ];

    expect(filtrarLineasPorNombre(lineas, '   '), lineas);
  });

  test('una linea valida tiene id positivo y nombre', () {
    expect(
      esLineaValida({'id_linea': 7, 'nombre_linea': 'Línea 7'}),
      isTrue,
    );
    expect(esLineaValida({'id_linea': 0, 'nombre_linea': 'Línea 7'}), isFalse);
    expect(esLineaValida({'id_linea': 7, 'nombre_linea': '  '}), isFalse);
    expect(esLineaValida(null), isFalse);
  });
}
