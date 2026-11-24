import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/linea_dropdown_item.dart';

void main() {
  group('LineaDropdownItem.fromRow', () {
    test('lee nombre y coordenadas de la fila de línea', () {
      final item = LineaDropdownItem.fromRow({
        'id_linea': 117,
        'nombre_linea': 'MiniBus 270',
        'origen_nombre': 'Plaza Tarija',
        'destino_nombre': 'Avenida Pantaleón Dalence',
        'latitud_origen': -17.3734399,
        'longitud_origen': -66.143066,
        'latitud_destino': -17.391853,
        'longitud_destino': -66.2194095,
      });

      expect(item.idLinea, 117);
      expect(item.nombreLinea, 'MiniBus 270');
      expect(item.origenNombre, 'Plaza Tarija');
      expect(item.destinoNombre, 'Avenida Pantaleón Dalence');
      expect(item.latitudOrigen, -17.3734399);
      expect(item.longitudOrigen, -66.143066);
      expect(item.latitudDestino, -17.391853);
      expect(item.longitudDestino, -66.2194095);
    });

    test('tolera coordenadas nulas y valores numéricos enteros', () {
      final item = LineaDropdownItem.fromRow({
        'id_linea': 281,
        'nombre_linea': 'Línea 281',
        'origen_nombre': null,
        'destino_nombre': null,
        'latitud_origen': -17,
        'longitud_origen': null,
        'latitud_destino': null,
        'longitud_destino': -66,
      });

      expect(item.origenNombre, isNull);
      expect(item.destinoNombre, isNull);
      expect(item.latitudOrigen, -17.0);
      expect(item.longitudOrigen, isNull);
      expect(item.latitudDestino, isNull);
      expect(item.longitudDestino, -66.0);
    });
  });
}
