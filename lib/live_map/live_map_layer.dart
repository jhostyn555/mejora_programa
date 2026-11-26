import 'package:flutter/material.dart';
import 'package:trufi_core_maps/trufi_core_maps.dart';

import 'live_map_state.dart';

TrufiLayer construirCapaMapaEnVivo({
  required EstadoMapaEnVivo estado,
  required int fotograma,
}) {
  if (!estado.visible) {
    return const TrufiLayer(id: 'mapa-en-vivo', layerLevel: 1500);
  }

  final markers = <TrufiMarker>[];
  for (final vehiculo in estado.vehiculos) {
    final fase = fotograma % 4;
    markers.add(
      TrufiMarker(
        id: 'vehiculo-en-vivo-${vehiculo.idVehiculo}',
        position: vehiculo.posicion,
        widget: _MarcadorTrufi(fase: fase),
        size: const Size(38, 38),
        allowOverlap: true,
        layerLevel: 1502,
        imageCacheKey: 'vehiculo_en_vivo_$fase',
      ),
    );
  }
  for (final punto in estado.puntosControl) {
    final fase = fotograma % 4;
    markers.add(
      TrufiMarker(
        id: 'punto-control-en-vivo-${punto.idPuntoControl}',
        position: punto.posicion,
        widget: _MarcadorControl(fase: fase),
        size: const Size(38, 38),
        allowOverlap: true,
        layerLevel: 1501,
        imageCacheKey: 'punto_control_en_vivo_$fase',
      ),
    );
  }

  return TrufiLayer(
    id: 'mapa-en-vivo',
    markers: List<TrufiMarker>.unmodifiable(markers),
    layerLevel: 1500,
  );
}

class _MarcadorTrufi extends StatelessWidget {
  const _MarcadorTrufi({required this.fase});

  final int fase;

  @override
  Widget build(BuildContext context) {
    final escala = 1 + fase * 0.04;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFFFC107).withValues(alpha: 0.9 - fase * 0.08),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.black87, width: 1.5),
      ),
      child: Transform.scale(
        scale: escala,
        child: const Icon(
          Icons.directions_bus,
          size: 22,
          color: Colors.black87,
        ),
      ),
    );
  }
}

class _MarcadorControl extends StatelessWidget {
  const _MarcadorControl({required this.fase});

  final int fase;

  @override
  Widget build(BuildContext context) {
    final escala = 1 + ((fase + 2) % 4) * 0.04;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92 - fase * 0.06),
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFF1976D2), width: 2),
      ),
      child: Transform.scale(
        scale: escala,
        child: const Icon(Icons.home, size: 20, color: Color(0xFF1976D2)),
      ),
    );
  }
}
