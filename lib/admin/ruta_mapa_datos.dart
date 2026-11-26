import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' as latlng;
import 'package:trufi/admin/ruta_preview.dart';
import 'package:trufi_core_maps/trufi_core_maps.dart';

const zoomInicialMapaRuta = 14.5;

const _centroPorDefecto = latlng.LatLng(-17.3988354, -66.1626903);
const colorIdaRuta = Color(0xFF1565C0);
const colorVueltaRuta = Color(0xFFFF8F00);
const colorCirculoRuta = Colors.white;
const colorBordeCirculoRuta = Color(0xFF1565C0);
const colorDestinoRuta = Color(0xFFE53935);

typedef _PuntoMapa = ({latlng.LatLng posicion, RutaPuntoTipo tipo});

class RutaMapaDatos {
  const RutaMapaDatos({
    required this.camera,
    required this.layer,
    required this.cantidadPuntos,
  });

  final TrufiCameraPosition camera;
  final TrufiLayer layer;
  final int cantidadPuntos;
}

RutaMapaDatos construirDatosMapaRuta(RutaPreview preview) {
  final puntos = _puntosValidos(preview.ida);

  final ida = _coordenadas(preview.ida);
  final vuelta = _coordenadas(preview.vuelta);
  final lines = <TrufiLine>[];

  if (ida.length >= 2) {
    lines.add(
      TrufiLine(
        id: 'ruta-preview-ida',
        position: List<latlng.LatLng>.unmodifiable(ida),
        color: colorIdaRuta,
        lineWidth: 5,
        activeDots: false,
        layerLevel: 2,
      ),
    );
  }
  if (vuelta.length >= 2) {
    lines.add(
      TrufiLine(
        id: 'ruta-preview-vuelta',
        position: List<latlng.LatLng>.unmodifiable(vuelta),
        color: colorVueltaRuta,
        lineWidth: 5,
        activeDots: true,
        layerLevel: 3,
      ),
    );
  }

  final markers = _marcadores(puntos);

  return RutaMapaDatos(
    camera: TrufiCameraPosition(
      target: _centro(puntos),
      zoom: zoomInicialMapaRuta,
    ),
    layer: TrufiLayer(
      id: 'ruta-preview',
      lines: List<TrufiLine>.unmodifiable(lines),
      markers: List<TrufiMarker>.unmodifiable(markers),
      layerLevel: 4,
    ),
    cantidadPuntos: puntos.length,
  );
}

List<_PuntoMapa> _puntosValidos(List<RutaPunto> puntos) {
  final resultado = <_PuntoMapa>[];
  for (final punto in puntos) {
    final posicion = _coordenada(punto);
    if (posicion == null) continue;
    resultado.add((posicion: posicion, tipo: punto.tipo));
  }
  return List<_PuntoMapa>.unmodifiable(resultado);
}

List<TrufiMarker> _marcadores(List<_PuntoMapa> puntos) => [
  for (final entry in puntos.asMap().entries)
    entry.value.tipo == RutaPuntoTipo.destino
        ? _marcadorDestino(indice: entry.key, punto: entry.value)
        : _marcadorCirculo(indice: entry.key, punto: entry.value),
];

TrufiMarker _marcadorCirculo({required int indice, required _PuntoMapa punto}) {
  return TrufiMarker(
    id: 'ruta-punto-$indice',
    position: punto.posicion,
    widget: Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        color: colorCirculoRuta,
        shape: BoxShape.circle,
        border: Border.all(color: colorBordeCirculoRuta, width: 2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ],
      ),
    ),
    size: const Size(12, 12),
    allowOverlap: true,
    layerLevel: 5,
    imageCacheKey: 'ruta_marcador_circulo_v2',
  );
}

TrufiMarker _marcadorDestino({required int indice, required _PuntoMapa punto}) {
  return TrufiMarker(
    id: 'ruta-punto-$indice',
    position: punto.posicion,
    widget: const Icon(
      Icons.place_rounded,
      color: colorDestinoRuta,
      size: 32,
      shadows: [
        Shadow(color: Color(0x4D000000), blurRadius: 4, offset: Offset(0, 2)),
      ],
    ),
    size: const Size(32, 32),
    alignment: Alignment.topCenter,
    allowOverlap: true,
    layerLevel: 5,
    imageCacheKey: 'ruta_marcador_destino_v1',
  );
}

List<latlng.LatLng> _coordenadas(List<RutaPunto> puntos) {
  final resultado = <latlng.LatLng>[];
  for (final punto in puntos) {
    final posicion = _coordenada(punto);
    if (posicion != null) resultado.add(posicion);
  }
  return List<latlng.LatLng>.unmodifiable(resultado);
}

latlng.LatLng? _coordenada(RutaPunto punto) {
  final latitud = punto.latitud;
  final longitud = punto.longitud;
  if (latitud == null || longitud == null) return null;
  if (latitud < -90 || latitud > 90) return null;
  if (longitud < -180 || longitud > 180) return null;
  return latlng.LatLng(latitud, longitud);
}

latlng.LatLng _centro(List<_PuntoMapa> puntos) {
  if (puntos.isEmpty) return _centroPorDefecto;
  final latitud = puntos.fold<double>(
    0,
    (total, punto) => total + punto.posicion.latitude,
  );
  final longitud = puntos.fold<double>(
    0,
    (total, punto) => total + punto.posicion.longitude,
  );
  return latlng.LatLng(latitud / puntos.length, longitud / puntos.length);
}
