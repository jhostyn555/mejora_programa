import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/control/tarifas_linea/tarifa_distancia_modelo.dart';
import 'package:trufi/control/tarifas_linea/tarifa_linea_modelo.dart';

void main() {
  group('ConfigTarifaDistancia', () {
    test('fromRow interpreta columnas y normaliza el modo', () {
      final config = ConfigTarifaDistancia.fromRow({
        'por_distancia': true,
        'modo_distancia': 'precios_direccion',
        'precio_por_km': '1.25',
        'precio_ida': 4,
        'precio_vuelta': '5,5',
      });

      expect(config.porDistancia, isTrue);
      expect(config.modo, ModoTarifaDistancia.preciosDireccion);
      expect(config.precioPorKm, 1.25);
      expect(config.precioIda, 4);
      expect(config.precioVuelta, 5.5);
    });

    test('fromRow usa base por km cuando el modo es desconocido', () {
      final config = ConfigTarifaDistancia.fromRow({
        'por_distancia': false,
        'modo_distancia': 'otro',
      });

      expect(config.porDistancia, isFalse);
      expect(config.modo, ModoTarifaDistancia.basePorKm);
    });

    test('toRow solo conserva los precios del modo activo', () {
      const config = ConfigTarifaDistancia(
        porDistancia: true,
        modo: ModoTarifaDistancia.basePorKm,
        precioPorKm: 2,
        precioIda: 9,
        precioVuelta: 9,
      );

      final row = config.toRow();
      expect(row['por_distancia'], isTrue);
      expect(row['modo_distancia'], 'base_por_km');
      expect(row['precio_por_km'], 2);
      expect(row['precio_ida'], isNull);
      expect(row['precio_vuelta'], isNull);
    });

    test('toRow desactivado limpia modo y precios', () {
      const config = ConfigTarifaDistancia(
        porDistancia: false,
        modo: ModoTarifaDistancia.preciosDireccion,
        precioIda: 4,
        precioVuelta: 5,
      );

      final row = config.toRow();
      expect(row['por_distancia'], isFalse);
      expect(row['modo_distancia'], isNull);
      expect(row['precio_por_km'], isNull);
      expect(row['precio_ida'], isNull);
      expect(row['precio_vuelta'], isNull);
    });

    test('resumen describe el modo activo', () {
      expect(
        const ConfigTarifaDistancia(
          porDistancia: true,
          modo: ModoTarifaDistancia.basePorKm,
          precioPorKm: 1.5,
        ).resumen,
        'Base + Bs. 1.50/km',
      );
      expect(
        const ConfigTarifaDistancia(
          porDistancia: true,
          modo: ModoTarifaDistancia.preciosDireccion,
          precioIda: 3,
          precioVuelta: 4,
        ).resumen,
        'Ida Bs. 3.00 · Vuelta Bs. 4.00',
      );
      expect(ConfigTarifaDistancia.desactivada.resumen, 'Precio unitario');
    });
  });

  group('calcularPrecioTarifaDistancia', () {
    test('sin distancia devuelve el monto base redondeado', () {
      expect(
        calcularPrecioTarifaDistancia(
          config: ConfigTarifaDistancia.desactivada,
          base: 2.5,
        ),
        2.5,
      );
    });

    test('base por km suma el kilometraje', () {
      const config = ConfigTarifaDistancia(
        porDistancia: true,
        modo: ModoTarifaDistancia.basePorKm,
        precioPorKm: 1.5,
      );

      expect(
        calcularPrecioTarifaDistancia(config: config, base: 3, distanciaKm: 2),
        6.0,
      );
    });

    test('base por km sin distancia usa el monto base', () {
      const config = ConfigTarifaDistancia(
        porDistancia: true,
        modo: ModoTarifaDistancia.basePorKm,
        precioPorKm: 1.5,
      );

      expect(calcularPrecioTarifaDistancia(config: config, base: 3), 3.0);
    });

    test('precios por dirección elige ida o vuelta', () {
      const config = ConfigTarifaDistancia(
        porDistancia: true,
        modo: ModoTarifaDistancia.preciosDireccion,
        precioIda: 5,
        precioVuelta: 6,
      );

      expect(
        calcularPrecioTarifaDistancia(config: config, base: 3, distanciaKm: 10),
        5,
      );
      expect(
        calcularPrecioTarifaDistancia(
          config: config,
          base: 3,
          distanciaKm: 10,
          esVuelta: true,
        ),
        6,
      );
    });
  });

  group('distanciaKmEntre', () {
    test('calcula el kilometraje y es simétrica', () {
      final ida = distanciaKmEntre(
        latitudOrigen: -17.7833,
        longitudOrigen: -63.1821,
        latitudDestino: -17.7533,
        longitudDestino: -63.1621,
      );
      final vuelta = distanciaKmEntre(
        latitudOrigen: -17.7533,
        longitudOrigen: -63.1621,
        latitudDestino: -17.7833,
        longitudDestino: -63.1821,
      );

      expect(ida, isNotNull);
      expect(ida, greaterThan(3.5));
      expect(ida, lessThan(4.5));
      expect(vuelta, closeTo(ida!, 1e-9));
    });

    test('devuelve null si faltan coordenadas', () {
      expect(
        distanciaKmEntre(
          latitudOrigen: -17.7833,
          longitudOrigen: null,
          latitudDestino: -17.7533,
          longitudDestino: -63.1621,
        ),
        isNull,
      );
    });
  });

  group('validaciones', () {
    test('validarPrecioTarifaDistancia exige número positivo', () {
      expect(
        validarPrecioTarifaDistancia('', etiqueta: 'el precio'),
        isNotNull,
      );
      expect(
        validarPrecioTarifaDistancia('abc', etiqueta: 'el precio'),
        'El precio debe ser un número válido',
      );
      expect(
        validarPrecioTarifaDistancia('-1', etiqueta: 'el precio'),
        'El precio no puede ser negativo',
      );
      expect(
        validarPrecioTarifaDistancia('1.234', etiqueta: 'el precio'),
        'El precio debe tener máximo 2 decimales',
      );
      expect(
        validarPrecioTarifaDistancia('1,50', etiqueta: 'el precio'),
        isNull,
      );
    });

    test('config desactivada no exige ubicación ni precios', () {
      expect(
        validarConfigTarifaDistancia(
          config: ConfigTarifaDistancia.desactivada,
          tieneOrigenDestino: false,
          requiereUbicacion: true,
        ),
        isNull,
      );
    });

    test('config activa exige ubicación cuando se solicita', () {
      const config = ConfigTarifaDistancia(
        porDistancia: true,
        modo: ModoTarifaDistancia.basePorKm,
        precioPorKm: 1,
      );

      expect(
        validarConfigTarifaDistancia(
          config: config,
          tieneOrigenDestino: false,
          requiereUbicacion: true,
        ),
        contains('no tiene origen y destino'),
      );
    });

    test('base por km exige precio mayor a cero', () {
      expect(
        validarConfigTarifaDistancia(
          config: const ConfigTarifaDistancia(
            porDistancia: true,
            modo: ModoTarifaDistancia.basePorKm,
          ),
          tieneOrigenDestino: true,
        ),
        'Escribe un precio por km mayor a 0',
      );
    });

    test('precios por dirección exige ida y vuelta', () {
      expect(
        validarConfigTarifaDistancia(
          config: const ConfigTarifaDistancia(
            porDistancia: true,
            modo: ModoTarifaDistancia.preciosDireccion,
            precioIda: 4,
          ),
          tieneOrigenDestino: true,
        ),
        'Escribe el precio de vuelta',
      );
      expect(
        validarConfigTarifaDistancia(
          config: const ConfigTarifaDistancia(
            porDistancia: true,
            modo: ModoTarifaDistancia.preciosDireccion,
            precioIda: 4,
            precioVuelta: 5,
          ),
          tieneOrigenDestino: true,
        ),
        isNull,
      );
    });
  });

  group('ConfigTarifaDistanciaLinea', () {
    test('fromRow lee configuración, geometría y distancias', () {
      final config = ConfigTarifaDistanciaLinea.fromRow({
        'id_linea': '10',
        'por_distancia': true,
        'modo_distancia': 'base_por_km',
        'precio_por_km': '1.5',
        'latitud_origen': -17.7833,
        'longitud_origen': -63.1821,
        'latitud_destino': -17.7533,
        'longitud_destino': -63.1621,
        'distancia_ida_km': 3.96,
        'distancia_vuelta_km': 3.96,
      });

      expect(config.idLinea, 10);
      expect(config.config.porDistancia, isTrue);
      expect(config.config.precioPorKm, 1.5);
      expect(config.tieneOrigenDestino, isTrue);
      expect(config.distanciaIdaKm, 3.96);
    });

    test('toRow incluye columnas y updatedAt opcional', () {
      const config = ConfigTarifaDistanciaLinea(
        idLinea: 10,
        config: ConfigTarifaDistancia(
          porDistancia: true,
          modo: ModoTarifaDistancia.basePorKm,
          precioPorKm: 1.5,
        ),
        latitudOrigen: -17.7833,
        longitudOrigen: -63.1821,
        latitudDestino: -17.7533,
        longitudDestino: -63.1621,
        distanciaIdaKm: 3.95678,
        distanciaVueltaKm: 3.95678,
      );

      final row = config.toRow(updatedAt: '2026-01-01T00:00:00Z');
      expect(row['id_linea'], 10);
      expect(row['por_distancia'], isTrue);
      expect(row['precio_por_km'], 1.5);
      expect(row['distancia_ida_km'], 3.96);
      expect(row['updated_at'], '2026-01-01T00:00:00Z');
      expect(config.toRow().containsKey('updated_at'), isFalse);
    });

    test('tieneOrigenDestino es falso con coordenadas inválidas', () {
      const config = ConfigTarifaDistanciaLinea(
        idLinea: 10,
        latitudOrigen: 200,
        longitudOrigen: -63,
        latitudDestino: -17,
        longitudDestino: -63,
      );

      expect(config.tieneOrigenDestino, isFalse);
      expect(esCoordenadaValida(200, -63), isFalse);
      expect(esCoordenadaValida(-17, -63), isTrue);
    });
  });

  group('TarifaGlobal con distancia', () {
    test('fromRow interpreta las columnas de distancia', () {
      final tarifa = TarifaGlobal.fromRow({
        'id_tarifa': 1,
        'tipo': 'normal',
        'monto': 2.5,
        'descripcion': '',
        'activo': true,
        'por_distancia': true,
        'modo_distancia': 'base_por_km',
        'precio_por_km': 1.25,
      });

      expect(tarifa.distancia.porDistancia, isTrue);
      expect(tarifa.distancia.precioPorKm, 1.25);
    });

    test('sin columnas de distancia queda desactivada', () {
      final tarifa = TarifaGlobal.fromRow({
        'id_tarifa': 1,
        'tipo': 'normal',
        'monto': 2.5,
      });

      expect(tarifa.distancia.porDistancia, isFalse);
    });
  });
}
