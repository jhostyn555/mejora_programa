import 'package:latlong2/latlong.dart' as latlng;

import 'tarifa_pago_datos.dart';

class RutaPagoDetalle {
  const RutaPagoDetalle({
    required this.nombreLinea,
    required this.nombreRuta,
    required this.origen,
    required this.destino,
    required this.distanciaKm,
    required this.distanciaTexto,
    required this.modo,
    required this.paradas,
    required this.puntosTrazado,
    this.puntosParada = const [],
    this.descripcionTrazado = '',
    this.tarifa,
  });

  final String nombreLinea;
  final String nombreRuta;
  final String origen;
  final String destino;
  final double distanciaKm;
  final String distanciaTexto;
  final String modo;
  final List<String> paradas;
  final List<latlng.LatLng> puntosTrazado;
  final List<latlng.LatLng> puntosParada;
  final String descripcionTrazado;
  final TarifaViaje? tarifa;

  int get cantidadParadas => paradas.length;

  RutaPagoDetalle copyWith({TarifaViaje? tarifa}) {
    return RutaPagoDetalle(
      nombreLinea: nombreLinea,
      nombreRuta: nombreRuta,
      origen: origen,
      destino: destino,
      distanciaKm: distanciaKm,
      distanciaTexto: distanciaTexto,
      modo: modo,
      paradas: paradas,
      puntosTrazado: puntosTrazado,
      puntosParada: puntosParada,
      descripcionTrazado: descripcionTrazado,
      tarifa: tarifa ?? this.tarifa,
    );
  }
}

RutaPagoDetalle? construirRutaPagoDetalle({
  required Map<String, dynamic> linea,
  Map<String, dynamic>? ruta,
  Iterable<Map<String, dynamic>> puntos = const [],
  Iterable<Map<String, dynamic>> paradas = const [],
}) {
  final nombreLinea = _texto(linea['nombre_linea'], fallback: 'Línea');
  final nombreRuta = _texto(
    ruta?['nombre_ruta'],
    fallback: '$nombreLinea - Ruta',
  );
  final puntosOrdenados = _ordenarPuntos(puntos);
  final sentidos = {
    for (final punto in puntosOrdenados)
      _texto(punto['sentido'], fallback: '').toLowerCase(),
  };
  final modo = _modo(sentidos);

  final paradasDeRuta = <String>[];
  final puntosParada = <latlng.LatLng>[];
  for (final punto in puntosOrdenados) {
    if (_texto(punto['punto_tipo'], fallback: '').toLowerCase() != 'parada') {
      continue;
    }
    final nombre = _texto(punto['nombre'], fallback: '');
    if (nombre.isNotEmpty && !paradasDeRuta.contains(nombre)) {
      paradasDeRuta.add(nombre);
    }
    final posicion = _coordenada(punto);
    if (posicion != null) puntosParada.add(posicion);
  }
  if (paradasDeRuta.isEmpty) {
    for (final parada in paradas) {
      final nombre = _texto(parada['nombre'], fallback: '');
      if (nombre.isNotEmpty && !paradasDeRuta.contains(nombre)) {
        paradasDeRuta.add(nombre);
      }
      final posicion = _coordenada(parada);
      if (posicion != null) puntosParada.add(posicion);
    }
  }

  final origen = _texto(
    linea['origen_nombre'],
    fallback: _nombrePunto(puntosOrdenados, 'origen', 'Origen'),
  );
  final destino = _texto(
    linea['destino_nombre'],
    fallback: _nombrePunto(puntosOrdenados, 'destino', 'Destino'),
  );
  final trazado = _trazado(puntosOrdenados, linea, paradas);
  final distanciaKm = _distanciaKm(trazado);
  final descripcion = _texto(
    ruta?['descripcion_trazado'],
    fallback: '$origen → $destino',
  );

  return RutaPagoDetalle(
    nombreLinea: nombreLinea,
    nombreRuta: nombreRuta,
    origen: origen,
    destino: destino,
    distanciaKm: distanciaKm,
    distanciaTexto:
        '${distanciaKm.toStringAsFixed(1).replaceFirst('.', ',')} km',
    modo: modo,
    paradas: List<String>.unmodifiable(paradasDeRuta),
    puntosTrazado: List<latlng.LatLng>.unmodifiable(trazado),
    puntosParada: List<latlng.LatLng>.unmodifiable(puntosParada),
    descripcionTrazado: descripcion,
  );
}

List<Map<String, dynamic>> _ordenarPuntos(
  Iterable<Map<String, dynamic>> puntos,
) {
  final resultado = List<Map<String, dynamic>>.from(puntos);
  resultado.sort((a, b) {
    final sentidoA = _prioridadSentido(a);
    final sentidoB = _prioridadSentido(b);
    if (sentidoA != sentidoB) return sentidoA.compareTo(sentidoB);
    return _numero(a['orden'])?.compareTo(_numero(b['orden']) ?? 0) ?? 0;
  });
  return List<Map<String, dynamic>>.unmodifiable(resultado);
}

int _prioridadSentido(Map<String, dynamic> punto) {
  final sentido = _texto(punto['sentido'], fallback: '').toLowerCase();
  if (sentido == 'ida') return 0;
  if (sentido == 'vuelta') return 1;
  return 2;
}

String _modo(Set<String> sentidos) {
  final tieneIda = sentidos.contains('ida');
  final tieneVuelta = sentidos.contains('vuelta');
  if (tieneIda && tieneVuelta) return 'Ida y vuelta';
  if (tieneIda) return 'Solo ida';
  if (tieneVuelta) return 'Solo vuelta';
  return 'Ruta';
}

String _nombrePunto(
  Iterable<Map<String, dynamic>> puntos,
  String tipo,
  String fallback,
) {
  for (final punto in puntos) {
    if (_texto(punto['punto_tipo'], fallback: '').toLowerCase() == tipo) {
      return _texto(punto['nombre'], fallback: fallback);
    }
  }
  return fallback;
}

List<latlng.LatLng> _trazado(
  List<Map<String, dynamic>> puntos,
  Map<String, dynamic> linea,
  Iterable<Map<String, dynamic>> paradas,
) {
  final ida = <latlng.LatLng>[];
  for (final punto in puntos) {
    if (_texto(punto['sentido'], fallback: '').toLowerCase() != 'ida') {
      continue;
    }
    final posicion = _coordenada(punto);
    if (posicion != null) ida.add(posicion);
  }
  if (ida.length >= 2) return ida;

  final todas = <latlng.LatLng>[];
  for (final punto in puntos) {
    final posicion = _coordenada(punto);
    if (posicion != null) todas.add(posicion);
  }
  if (todas.length >= 2) return todas;

  final alternativo = <latlng.LatLng?>[
    _coordenada(linea, latitud: 'latitud_origen', longitud: 'longitud_origen'),
    for (final parada in paradas) _coordenada(parada),
    _coordenada(
      linea,
      latitud: 'latitud_destino',
      longitud: 'longitud_destino',
    ),
  ].whereType<latlng.LatLng>().toList(growable: false);
  return alternativo;
}

double _distanciaKm(List<latlng.LatLng> puntos) {
  if (puntos.length < 2) return 0;
  final distancia = latlng.Distance();
  var total = 0.0;
  for (var i = 1; i < puntos.length; i++) {
    total += distancia.as(
      latlng.LengthUnit.Kilometer,
      puntos[i - 1],
      puntos[i],
    );
  }
  return total;
}

latlng.LatLng? _coordenada(
  Map<String, dynamic> fila, {
  String latitud = 'latitud',
  String longitud = 'longitud',
}) {
  final lat = _numero(fila[latitud]);
  final lng = _numero(fila[longitud]);
  if (lat == null || lng == null) return null;
  if (lat < -90 || lat > 90) return null;
  if (lng < -180 || lng > 180) return null;
  return latlng.LatLng(lat.toDouble(), lng.toDouble());
}

num? _numero(Object? valor) {
  if (valor is num) return valor;
  if (valor is String) return num.tryParse(valor.trim());
  return null;
}

String _texto(Object? valor, {required String fallback}) {
  final texto = valor?.toString().trim() ?? '';
  return texto.isEmpty ? fallback : texto;
}
