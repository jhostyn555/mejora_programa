import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/cliente/tarifa_pago_datos.dart';
import 'package:trufi/control/tarifas_linea/tarifa_distancia_modelo.dart';
import 'package:trufi/control/tarifas_linea/tarifa_linea_modelo.dart';

TarifaGlobal _global({
  int id = 1,
  String tipo = 'Normal',
  double monto = 3,
  ConfigTarifaDistancia distancia = ConfigTarifaDistancia.desactivada,
}) {
  return TarifaGlobal(
    id: id,
    tipo: tipo,
    monto: monto,
    descripcion: '',
    activo: true,
    distancia: distancia,
  );
}

TarifaLineaOverride _override({
  int idLinea = 7,
  String tipo = 'Normal',
  double monto = 0,
}) {
  return TarifaLineaOverride(idLinea: idLinea, tipo: tipo, monto: monto);
}

void main() {
  test('devuelve null cuando no hay tarifas globales', () {
    final tarifa = calcularTarifaViaje(
      globales: const [],
      overrides: const [],
      idLinea: 7,
      distanciaRutaKm: 4,
    );

    expect(tarifa, isNull);
  });

  test('usa la tarifa normal y su override sin configuración de distancia', () {
    final tarifa = calcularTarifaViaje(
      globales: [
        _global(id: 1, tipo: 'Estudiante', monto: 2),
        _global(id: 2, tipo: 'Normal', monto: 3),
      ],
      overrides: [_override(monto: 4)],
      idLinea: 7,
      distanciaRutaKm: 12,
    );

    expect(tarifa, isNotNull);
    expect(tarifa!.tipo, 'Normal');
    expect(tarifa.base, 4);
    expect(tarifa.monto, 4);
    expect(tarifa.porDistancia, isFalse);
    expect(tarifa.permiteElegirDireccion, isFalse);
    expect(tarifa.personalizada, isTrue);
    expect(tarifa.detalleTexto, 'Precio unitario · Normal');
  });

  test('hereda la configuración global de base por km', () {
    final tarifa = calcularTarifaViaje(
      globales: [
        _global(
          distancia: const ConfigTarifaDistancia(
            porDistancia: true,
            modo: ModoTarifaDistancia.basePorKm,
            precioPorKm: 1.5,
          ),
        ),
      ],
      overrides: const [],
      idLinea: 7,
      distanciaRutaKm: 2,
    );

    expect(tarifa, isNotNull);
    expect(tarifa!.porDistancia, isTrue);
    expect(tarifa.configuracionLinea, isFalse);
    expect(tarifa.distanciaKm, 2);
    expect(tarifa.monto, 6);
    expect(tarifa.detalleTexto, contains('Bs. 3.00 + 2.00 km'));
    expect(tarifa.detalleTexto, contains('Bs. 1.50/km'));
  });

  test(
    'la configuración de la línea tiene prioridad y permite elegir ida o vuelta',
    () {
      final configuracionLinea = ConfigTarifaDistanciaLinea(
        idLinea: 7,
        config: const ConfigTarifaDistancia(
          porDistancia: true,
          modo: ModoTarifaDistancia.preciosDireccion,
          precioIda: 5,
          precioVuelta: 6,
        ),
        distanciaIdaKm: 4,
      );

      final ida = calcularTarifaViaje(
        globales: [
          _global(
            distancia: const ConfigTarifaDistancia(
              porDistancia: true,
              modo: ModoTarifaDistancia.basePorKm,
              precioPorKm: 1,
            ),
          ),
        ],
        overrides: const [],
        idLinea: 7,
        configuracionLinea: configuracionLinea,
        distanciaRutaKm: 10,
      );
      final vuelta = calcularTarifaViaje(
        globales: [
          _global(
            distancia: const ConfigTarifaDistancia(
              porDistancia: true,
              modo: ModoTarifaDistancia.basePorKm,
              precioPorKm: 1,
            ),
          ),
        ],
        overrides: const [],
        idLinea: 7,
        configuracionLinea: configuracionLinea,
        distanciaRutaKm: 10,
        esVuelta: true,
      );

      expect(ida, isNotNull);
      expect(ida!.configuracionLinea, isTrue);
      expect(ida.monto, 5);
      expect(ida.detalleTexto, 'Ida · Bs. 5.00');
      expect(ida.permiteElegirDireccion, isTrue);
      expect(vuelta, isNotNull);
      expect(vuelta!.monto, 6);
      expect(vuelta.detalleTexto, 'Vuelta · Bs. 6.00');
    },
  );

  test('una configuración de línea desactivada no hereda la global', () {
    final tarifa = calcularTarifaViaje(
      globales: [
        _global(
          distancia: const ConfigTarifaDistancia(
            porDistancia: true,
            modo: ModoTarifaDistancia.basePorKm,
            precioPorKm: 2,
          ),
        ),
      ],
      overrides: const [],
      idLinea: 7,
      configuracionLinea: const ConfigTarifaDistanciaLinea(idLinea: 7),
      distanciaRutaKm: 10,
    );

    expect(tarifa, isNotNull);
    expect(tarifa!.porDistancia, isFalse);
    expect(tarifa.monto, 3);
    expect(tarifa.configuracionLinea, isTrue);
    expect(tarifa.origenTexto, 'Tarifa de la línea');
    expect(tarifa.detalleTexto, 'Precio unitario · Normal');
  });

  test('devuelve null si falta el precio por km de la configuración', () {
    final tarifa = calcularTarifaViaje(
      globales: [
        _global(
          distancia: const ConfigTarifaDistancia(
            porDistancia: true,
            modo: ModoTarifaDistancia.basePorKm,
          ),
        ),
      ],
      overrides: const [],
      idLinea: 7,
      distanciaRutaKm: 10,
    );

    expect(tarifa, isNull);
  });

  test('devuelve null si falta el precio de la dirección elegida', () {
    const configuracion = ConfigTarifaDistanciaLinea(
      idLinea: 7,
      config: ConfigTarifaDistancia(
        porDistancia: true,
        modo: ModoTarifaDistancia.preciosDireccion,
        precioIda: 5,
      ),
    );

    final ida = calcularTarifaViaje(
      globales: [_global()],
      overrides: const [],
      idLinea: 7,
      configuracionLinea: configuracion,
      distanciaRutaKm: 4,
    );
    final vuelta = calcularTarifaViaje(
      globales: [_global()],
      overrides: const [],
      idLinea: 7,
      configuracionLinea: configuracion,
      distanciaRutaKm: 4,
      esVuelta: true,
    );

    expect(ida, isNotNull);
    expect(ida!.monto, 5);
    expect(ida.permiteElegirDireccion, isFalse);
    expect(vuelta, isNull);
  });

  test('usa la distancia de la ruta cuando la línea no la tiene guardada', () {
    final tarifa = calcularTarifaViaje(
      globales: [_global(monto: 1)],
      overrides: const [],
      idLinea: 7,
      configuracionLinea: const ConfigTarifaDistanciaLinea(
        idLinea: 7,
        config: ConfigTarifaDistancia(
          porDistancia: true,
          modo: ModoTarifaDistancia.basePorKm,
          precioPorKm: 2,
        ),
      ),
      distanciaRutaKm: 2.5,
    );

    expect(tarifa, isNotNull);
    expect(tarifa!.distanciaKm, 2.5);
    expect(tarifa.monto, 6);
  });
}
