import 'package:latlong2/latlong.dart' as latlng;

/// Modo de cálculo de una tarifa por distancia.
enum ModoTarifaDistancia { basePorKm, preciosDireccion }

extension ModoTarifaDistanciaX on ModoTarifaDistancia {
  String get valorDb => switch (this) {
    ModoTarifaDistancia.basePorKm => 'base_por_km',
    ModoTarifaDistancia.preciosDireccion => 'precios_direccion',
  };

  String get etiqueta => switch (this) {
    ModoTarifaDistancia.basePorKm => 'Base + distancia × precio/km',
    ModoTarifaDistancia.preciosDireccion => 'Precio por dirección',
  };

  String get descripcion => switch (this) {
    ModoTarifaDistancia.basePorKm =>
      'Suma al monto base el kilometraje recorrido por el precio por km.',
    ModoTarifaDistancia.preciosDireccion =>
      'Usa un precio fijo para el viaje de ida y otro para el de vuelta.',
  };
}

ModoTarifaDistancia? modoTarifaDistanciaDesdeDb(dynamic valor) {
  switch (_texto(valor).toLowerCase()) {
    case 'base_por_km':
      return ModoTarifaDistancia.basePorKm;
    case 'precios_direccion':
      return ModoTarifaDistancia.preciosDireccion;
    default:
      return null;
  }
}

/// Configuración de distancia de una tarifa global (por tipo).
class ConfigTarifaDistancia {
  const ConfigTarifaDistancia({
    this.porDistancia = false,
    this.modo = ModoTarifaDistancia.basePorKm,
    this.precioPorKm,
    this.precioIda,
    this.precioVuelta,
  });

  static const desactivada = ConfigTarifaDistancia();

  final bool porDistancia;
  final ModoTarifaDistancia modo;
  final double? precioPorKm;
  final double? precioIda;
  final double? precioVuelta;

  factory ConfigTarifaDistancia.fromRow(Map<String, dynamic> row) {
    return ConfigTarifaDistancia(
      porDistancia: _booleano(row['por_distancia']),
      modo:
          modoTarifaDistanciaDesdeDb(row['modo_distancia']) ??
          ModoTarifaDistancia.basePorKm,
      precioPorKm: _decimal(row['precio_por_km']),
      precioIda: _decimal(row['precio_ida']),
      precioVuelta: _decimal(row['precio_vuelta']),
    );
  }

  Map<String, dynamic> toRow() {
    final activa = porDistancia;
    return {
      'por_distancia': activa,
      'modo_distancia': activa ? modo.valorDb : null,
      'precio_por_km': activa && modo == ModoTarifaDistancia.basePorKm
          ? precioPorKm
          : null,
      'precio_ida': activa && modo == ModoTarifaDistancia.preciosDireccion
          ? precioIda
          : null,
      'precio_vuelta': activa && modo == ModoTarifaDistancia.preciosDireccion
          ? precioVuelta
          : null,
    };
  }

  ConfigTarifaDistancia copyWith({
    bool? porDistancia,
    ModoTarifaDistancia? modo,
    double? precioPorKm,
    double? precioIda,
    double? precioVuelta,
  }) {
    return ConfigTarifaDistancia(
      porDistancia: porDistancia ?? this.porDistancia,
      modo: modo ?? this.modo,
      precioPorKm: precioPorKm ?? this.precioPorKm,
      precioIda: precioIda ?? this.precioIda,
      precioVuelta: precioVuelta ?? this.precioVuelta,
    );
  }

  String get resumen {
    if (!porDistancia) return 'Precio unitario';
    switch (modo) {
      case ModoTarifaDistancia.basePorKm:
        return 'Base + ${formatearBs(precioPorKm)}/km';
      case ModoTarifaDistancia.preciosDireccion:
        return 'Ida ${formatearBs(precioIda)} · '
            'Vuelta ${formatearBs(precioVuelta)}';
    }
  }
}

/// Configuración de distancia de una línea, con la geometría usada para
/// estimar el kilometraje.
class ConfigTarifaDistanciaLinea {
  const ConfigTarifaDistanciaLinea({
    required this.idLinea,
    this.config = ConfigTarifaDistancia.desactivada,
    this.latitudOrigen,
    this.longitudOrigen,
    this.latitudDestino,
    this.longitudDestino,
    this.distanciaIdaKm,
    this.distanciaVueltaKm,
  });

  final int idLinea;
  final ConfigTarifaDistancia config;
  final double? latitudOrigen;
  final double? longitudOrigen;
  final double? latitudDestino;
  final double? longitudDestino;
  final double? distanciaIdaKm;
  final double? distanciaVueltaKm;

  bool get tieneOrigenDestino =>
      esCoordenadaValida(latitudOrigen, longitudOrigen) &&
      esCoordenadaValida(latitudDestino, longitudDestino);

  factory ConfigTarifaDistanciaLinea.fromRow(Map<String, dynamic> row) {
    return ConfigTarifaDistanciaLinea(
      idLinea: _entero(row['id_linea']) ?? 0,
      config: ConfigTarifaDistancia.fromRow(row),
      latitudOrigen: _decimal(row['latitud_origen']),
      longitudOrigen: _decimal(row['longitud_origen']),
      latitudDestino: _decimal(row['latitud_destino']),
      longitudDestino: _decimal(row['longitud_destino']),
      distanciaIdaKm: _decimal(row['distancia_ida_km']),
      distanciaVueltaKm: _decimal(row['distancia_vuelta_km']),
    );
  }

  Map<String, dynamic> toRow({String? updatedAt}) {
    return {
      'id_linea': idLinea,
      ...config.toRow(),
      'latitud_origen': latitudOrigen,
      'longitud_origen': longitudOrigen,
      'latitud_destino': latitudDestino,
      'longitud_destino': longitudDestino,
      'distancia_ida_km': redondearTarifa(distanciaIdaKm),
      'distancia_vuelta_km': redondearTarifa(distanciaVueltaKm),
      'updated_at': ?updatedAt,
    };
  }

  ConfigTarifaDistanciaLinea copyWith({
    int? idLinea,
    ConfigTarifaDistancia? config,
    double? latitudOrigen,
    double? longitudOrigen,
    double? latitudDestino,
    double? longitudDestino,
    double? distanciaIdaKm,
    double? distanciaVueltaKm,
  }) {
    return ConfigTarifaDistanciaLinea(
      idLinea: idLinea ?? this.idLinea,
      config: config ?? this.config,
      latitudOrigen: latitudOrigen ?? this.latitudOrigen,
      longitudOrigen: longitudOrigen ?? this.longitudOrigen,
      latitudDestino: latitudDestino ?? this.latitudDestino,
      longitudDestino: longitudDestino ?? this.longitudDestino,
      distanciaIdaKm: distanciaIdaKm ?? this.distanciaIdaKm,
      distanciaVueltaKm: distanciaVueltaKm ?? this.distanciaVueltaKm,
    );
  }
}

/// Distancia en kilómetros entre dos coordenadas (línea recta).
double? distanciaKmEntre({
  double? latitudOrigen,
  double? longitudOrigen,
  double? latitudDestino,
  double? longitudDestino,
}) {
  if (!esCoordenadaValida(latitudOrigen, longitudOrigen)) return null;
  if (!esCoordenadaValida(latitudDestino, longitudDestino)) return null;
  const distancia = latlng.Distance(roundResult: false);
  return distancia.as(
    latlng.LengthUnit.Kilometer,
    latlng.LatLng(latitudOrigen!, longitudOrigen!),
    latlng.LatLng(latitudDestino!, longitudDestino!),
  );
}

/// Precio estimado de un viaje según la configuración de distancia.
double calcularPrecioTarifaDistancia({
  required ConfigTarifaDistancia config,
  required double base,
  double? distanciaKm,
  bool esVuelta = false,
}) {
  if (!config.porDistancia) return redondearTarifa(base) ?? base;

  switch (config.modo) {
    case ModoTarifaDistancia.basePorKm:
      final km = distanciaKm ?? 0;
      return redondearTarifa(base + km * (config.precioPorKm ?? 0)) ?? base;
    case ModoTarifaDistancia.preciosDireccion:
      final precio = esVuelta ? config.precioVuelta : config.precioIda;
      return redondearTarifa(precio) ?? redondearTarifa(base) ?? base;
  }
}

bool esCoordenadaValida(double? latitud, double? longitud) {
  if (latitud == null || longitud == null) return false;
  if (!latitud.isFinite || !longitud.isFinite) return false;
  if (latitud < -90 || latitud > 90) return false;
  if (longitud < -180 || longitud > 180) return false;
  return true;
}

String formatearBs(double? valor) {
  if (valor == null) return 'Bs. 0.00';
  return 'Bs. ${valor.toStringAsFixed(2)}';
}

String formatearDistanciaKm(double? valor) {
  if (valor == null) return '—';
  return '${valor.toStringAsFixed(2)} km';
}

double? redondearTarifa(double? valor) {
  if (valor == null) return null;
  return (valor * 100).roundToDouble() / 100;
}

String? validarPrecioTarifaDistancia(
  String? valor, {
  required String etiqueta,
}) {
  final texto = (valor ?? '').trim();
  if (texto.isEmpty) return 'Escribe $etiqueta';
  final normalizado = texto.replaceAll(',', '.');
  final numero = double.tryParse(normalizado);
  if (numero == null) return 'El precio debe ser un número válido';
  if (numero < 0) return 'El precio no puede ser negativo';
  final parteDecimal = normalizado.split('.').last;
  if (normalizado.contains('.') && parteDecimal.length > 2) {
    return 'El precio debe tener máximo 2 decimales';
  }
  return null;
}

String? validarConfigTarifaDistancia({
  required ConfigTarifaDistancia config,
  required bool tieneOrigenDestino,
  bool requiereUbicacion = false,
}) {
  if (!config.porDistancia) return null;

  if (requiereUbicacion && !tieneOrigenDestino) {
    return 'La línea no tiene origen y destino definidos. '
        'Configúralos en Líneas para usar la tarifa por distancia.';
  }

  switch (config.modo) {
    case ModoTarifaDistancia.basePorKm:
      final precio = config.precioPorKm;
      if (precio == null || precio <= 0) {
        return 'Escribe un precio por km mayor a 0';
      }
    case ModoTarifaDistancia.preciosDireccion:
      if (config.precioIda == null) return 'Escribe el precio de ida';
      if (config.precioVuelta == null) return 'Escribe el precio de vuelta';
  }

  return null;
}

String _texto(dynamic valor) => valor == null ? '' : valor.toString();

int? _entero(dynamic valor) {
  if (valor is int) return valor;
  if (valor is num) return valor.toInt();
  return int.tryParse(_texto(valor));
}

double? _decimal(dynamic valor) {
  if (valor is num) return valor.toDouble();
  final texto = _texto(valor).trim().replaceAll(',', '.');
  if (texto.isEmpty) return null;
  return double.tryParse(texto);
}

bool _booleano(dynamic valor) {
  if (valor is bool) return valor;
  if (valor is num) return valor == 1;
  return _texto(valor).toLowerCase() == 'true';
}
