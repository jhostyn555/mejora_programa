import '../control/tarifas_linea/tarifa_distancia_modelo.dart';
import '../control/tarifas_linea/tarifa_linea_modelo.dart';

/// Tarifa calculada para un viaje del cliente.
class TarifaViaje {
  const TarifaViaje({
    required this.tipo,
    required this.monto,
    required this.base,
    required this.config,
    required this.distanciaKm,
    required this.esVuelta,
    required this.configuracionLinea,
    required this.personalizada,
  });

  final String tipo;
  final double monto;
  final double base;
  final ConfigTarifaDistancia config;
  final double? distanciaKm;
  final bool esVuelta;
  final bool configuracionLinea;
  final bool personalizada;

  bool get porDistancia => config.porDistancia;

  bool get permiteElegirDireccion =>
      porDistancia &&
      config.modo == ModoTarifaDistancia.preciosDireccion &&
      config.precioIda != null &&
      config.precioVuelta != null;

  String get montoTexto => formatearBs(monto);

  String get origenTexto =>
      configuracionLinea ? 'Tarifa de la línea' : 'Tarifa global';

  String get detalleTexto {
    if (!porDistancia) return 'Precio unitario · $tipo';
    switch (config.modo) {
      case ModoTarifaDistancia.basePorKm:
        return '${formatearBs(base)} + ${formatearDistanciaKm(distanciaKm)} '
            '× ${formatearBs(config.precioPorKm)}/km';
      case ModoTarifaDistancia.preciosDireccion:
        final precio = esVuelta ? config.precioVuelta : config.precioIda;
        return '${esVuelta ? 'Vuelta' : 'Ida'} · ${formatearBs(precio)}';
    }
  }
}

/// Calcula la tarifa de una línea a partir de las tarifas globales, los
/// overrides de la línea y su configuración de distancia.
///
/// Se usa la tarifa de tipo "normal" (o la primera disponible). Si la línea
/// tiene configuración propia, esta manda incluso si está desactivada; si no
/// existe, se hereda la configuración global del tipo de tarifa elegido.
TarifaViaje? calcularTarifaViaje({
  required List<TarifaGlobal> globales,
  required List<TarifaLineaOverride> overrides,
  required int idLinea,
  ConfigTarifaDistanciaLinea? configuracionLinea,
  double? distanciaRutaKm,
  bool esVuelta = false,
}) {
  if (globales.isEmpty) return null;

  final efectivas = combinarTarifasPorLinea(
    globales: globales,
    overrides: overrides,
    idLinea: idLinea,
  );
  if (efectivas.isEmpty) return null;

  TarifaEfectivaPorLinea? efectiva;
  for (final tarifa in efectivas) {
    if (_normalizar(tarifa.tipo) == 'normal') {
      efectiva = tarifa;
      break;
    }
  }
  efectiva ??= efectivas.first;

  TarifaGlobal? global;
  for (final tarifa in globales) {
    if (_normalizar(tarifa.tipo) == _normalizar(efectiva.tipo)) {
      global = tarifa;
      break;
    }
  }
  global ??= globales.first;

  final configLinea = configuracionLinea?.config;
  final config = configLinea ?? global.distancia;
  final usaConfiguracionLinea = configLinea != null && config.porDistancia;

  double? distancia;
  if (usaConfiguracionLinea && configuracionLinea != null) {
    distancia =
        (esVuelta
            ? configuracionLinea.distanciaVueltaKm
            : configuracionLinea.distanciaIdaKm) ??
        distanciaRutaKm ??
        distanciaKmEntre(
          latitudOrigen: configuracionLinea.latitudOrigen,
          longitudOrigen: configuracionLinea.longitudOrigen,
          latitudDestino: configuracionLinea.latitudDestino,
          longitudDestino: configuracionLinea.longitudDestino,
        );
  } else if (config.porDistancia) {
    distancia = distanciaRutaKm;
  }

  if (!_configuracionCompleta(config, esVuelta)) return null;

  final monto = calcularPrecioTarifaDistancia(
    config: config,
    base: efectiva.monto,
    distanciaKm: distancia,
    esVuelta: esVuelta,
  );

  return TarifaViaje(
    tipo: efectiva.tipo,
    monto: monto,
    base: efectiva.monto,
    config: config,
    distanciaKm: distancia,
    esVuelta: esVuelta,
    configuracionLinea: configLinea != null,
    personalizada: efectiva.personalizada,
  );
}

String _normalizar(String valor) => valor.trim().toLowerCase();

bool _configuracionCompleta(ConfigTarifaDistancia config, bool esVuelta) {
  if (!config.porDistancia) return true;
  switch (config.modo) {
    case ModoTarifaDistancia.basePorKm:
      return config.precioPorKm != null;
    case ModoTarifaDistancia.preciosDireccion:
      return esVuelta ? config.precioVuelta != null : config.precioIda != null;
  }
}
