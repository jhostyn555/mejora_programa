import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' as latlng;
import 'package:trufi/admin/punto_control.dart';
import 'package:trufi/admin/ruta_preview.dart';

class ResumenMapaRuta {
  const ResumenMapaRuta({
    required this.distanciaKm,
    required this.cantidadParadas,
  });

  final double distanciaKm;
  final int cantidadParadas;

  String get distanciaTexto => '${distanciaKm.toStringAsFixed(1)} km';
}

ResumenMapaRuta calcularResumenMapaRuta(RutaPreview preview) {
  final puntos = <latlng.LatLng>[];
  for (final punto in preview.ida) {
    final coordenada = _coordenada(punto.latitud, punto.longitud);
    if (coordenada != null) {
      puntos.add(coordenada);
    }
  }

  const distancia = latlng.Distance(roundResult: false);
  var total = 0.0;
  for (var i = 1; i < puntos.length; i++) {
    total += distancia.as(
      latlng.LengthUnit.Kilometer,
      puntos[i - 1],
      puntos[i],
    );
  }

  return ResumenMapaRuta(
    distanciaKm: total,
    cantidadParadas: preview.paradas.length,
  );
}

latlng.LatLng? _coordenada(double? latitud, double? longitud) {
  if (!esRangoCoordenadas(latitud, longitud)) return null;
  return latlng.LatLng(latitud!, longitud!);
}

class ResumenMapaRutaView extends StatelessWidget {
  const ResumenMapaRutaView({
    super.key,
    required this.resumen,
    this.compacto = false,
  });

  final ResumenMapaRuta resumen;
  final bool compacto;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final estilo = theme.textTheme.bodyMedium?.copyWith(
      fontWeight: FontWeight.w600,
      color: theme.colorScheme.onSurface,
    );

    return Wrap(
      spacing: compacto ? 10 : 16,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _DatoResumen(
          icon: Icons.route_rounded,
          texto: 'Distancia: ${resumen.distanciaTexto}',
          clave: const Key('resumen-ruta-distancia'),
          color: theme.colorScheme.primary,
          estilo: estilo,
        ),
        _DatoResumen(
          icon: Icons.place_rounded,
          texto: 'Paradas: ${resumen.cantidadParadas}',
          clave: const Key('resumen-ruta-paradas'),
          color: theme.colorScheme.primary,
          estilo: estilo,
        ),
      ],
    );
  }
}

class _DatoResumen extends StatelessWidget {
  const _DatoResumen({
    required this.icon,
    required this.texto,
    required this.clave,
    required this.color,
    required this.estilo,
  });

  final IconData icon;
  final String texto;
  final Key clave;
  final Color color;
  final TextStyle? estilo;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            texto,
            key: clave,
            style: estilo,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class ResumenMapaRutaOverlay extends StatelessWidget {
  const ResumenMapaRutaOverlay({
    super.key,
    required this.preview,
    required this.child,
  });

  final RutaPreview preview;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(child: child),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 92),
              child: IgnorePointer(
                child: Card(
                  elevation: 2,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: ResumenMapaRutaView(
                      resumen: calcularResumenMapaRuta(preview),
                      compacto: true,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
