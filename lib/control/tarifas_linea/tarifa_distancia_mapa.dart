import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:trufi/control/tarifas_linea/tarifa_distancia_modelo.dart';
import 'package:trufi_core_maps/trufi_core_maps.dart';

const _estiloMapa = 'https://maps.trufi.app/styles/osm-liberty/style.json';
const _zoomMapa = 14.0;

typedef PuntosTarifaDistancia = ({
  double latitudOrigen,
  double longitudOrigen,
  double latitudDestino,
  double longitudDestino,
});

/// Permite elegir en el mapa el origen y el destino de la tarifa.
///
/// Devuelve `null` si el usuario cancela cualquiera de las dos selecciones.
Future<PuntosTarifaDistancia?> elegirOrigenDestinoEnMapa({
  required BuildContext context,
  required String nombreOrigen,
  required String nombreDestino,
  double? latitudOrigen,
  double? longitudOrigen,
  double? latitudDestino,
  double? longitudDestino,
}) async {
  final origen = await _elegirPunto(
    context,
    titulo: nombreOrigen.trim().isEmpty
        ? 'Seleccionar origen'
        : 'Origen: ${nombreOrigen.trim()}',
    latitud: latitudOrigen,
    longitud: longitudOrigen,
  );
  if (origen == null || !context.mounted) return null;

  final destino = await _elegirPunto(
    context,
    titulo: nombreDestino.trim().isEmpty
        ? 'Seleccionar destino'
        : 'Destino: ${nombreDestino.trim()}',
    latitud: latitudDestino,
    longitud: longitudDestino,
  );
  if (destino == null) return null;

  return (
    latitudOrigen: origen.latitude,
    longitudOrigen: origen.longitude,
    latitudDestino: destino.latitude,
    longitudDestino: destino.longitude,
  );
}

Future<MapLocationResult?> _elegirPunto(
  BuildContext context, {
  required String titulo,
  double? latitud,
  double? longitud,
}) {
  final tieneInicial = esCoordenadaValida(latitud, longitud);
  return Navigator.of(context).push<MapLocationResult>(
    MaterialPageRoute<MapLocationResult>(
      builder: (_) => ChooseOnMapScreen(
        configuration: ChooseOnMapConfiguration(
          title: titulo,
          confirmButtonText: 'Usar este punto',
          initialLatitude: tieneInicial ? latitud : null,
          initialLongitude: tieneInicial ? longitud : null,
          initialZoom: _zoomMapa,
        ),
      ),
    ),
  );
}

/// Muestra en el mapa el recorrido origen → destino de la tarifa.
Future<void> verOrigenDestinoEnMapa({
  required BuildContext context,
  required String nombreOrigen,
  required String nombreDestino,
  required double latitudOrigen,
  required double longitudOrigen,
  required double latitudDestino,
  required double longitudDestino,
  double? distanciaIdaKm,
  double? distanciaVueltaKm,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _TarifaDistanciaMapaDialog(
      nombreOrigen: nombreOrigen,
      nombreDestino: nombreDestino,
      origen: LatLng(latitudOrigen, longitudOrigen),
      destino: LatLng(latitudDestino, longitudDestino),
      distanciaIdaKm: distanciaIdaKm,
      distanciaVueltaKm: distanciaVueltaKm,
    ),
  );
}

class _TarifaDistanciaMapaDialog extends StatelessWidget {
  const _TarifaDistanciaMapaDialog({
    required this.nombreOrigen,
    required this.nombreDestino,
    required this.origen,
    required this.destino,
    this.distanciaIdaKm,
    this.distanciaVueltaKm,
  });

  final String nombreOrigen;
  final String nombreDestino;
  final LatLng origen;
  final LatLng destino;
  final double? distanciaIdaKm;
  final double? distanciaVueltaKm;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final altoMapa = (size.height * 0.55).clamp(260.0, 460.0).toDouble();
    final centro = LatLng(
      (origen.latitude + destino.latitude) / 2,
      (origen.longitude + destino.longitude) / 2,
    );

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 900,
          maxHeight: size.height * 0.9,
        ),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Recorrido de la tarifa',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      key: const Key('tarifa-distancia-mapa-cerrar'),
                      icon: const Icon(Icons.close),
                      tooltip: 'Cerrar',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                Text(
                  '${_nombre(nombreOrigen, 'Origen')} → '
                  '${_nombre(nombreDestino, 'Destino')}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    key: const Key('tarifa-distancia-mapa'),
                    height: altoMapa,
                    child: TrufiMap(
                      styleString: _estiloMapa,
                      initialCamera: TrufiCameraPosition(
                        target: centro,
                        zoom: _zoomMapa,
                      ),
                      layers: [
                        TrufiLayer(
                          id: 'tarifa-distancia',
                          lines: [
                            TrufiLine(
                              id: 'tarifa-distancia-linea',
                              position: [origen, destino],
                              color: const Color(0xFF1565C0),
                              lineWidth: 5,
                              activeDots: false,
                              layerLevel: 2,
                            ),
                          ],
                          markers: [_marcadorOrigen(), _marcadorDestino()],
                          layerLevel: 3,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 16,
                  runSpacing: 6,
                  children: [
                    _dato(
                      Icons.arrow_forward,
                      'Ida: ${formatearDistanciaKm(distanciaIdaKm)}',
                    ),
                    _dato(
                      Icons.arrow_back,
                      'Vuelta: ${formatearDistanciaKm(distanciaVueltaKm)}',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  TrufiMarker _marcadorOrigen() {
    return TrufiMarker(
      id: 'tarifa-distancia-origen',
      position: origen,
      widget: const Icon(Icons.trip_origin, color: Colors.green, size: 28),
      size: const Size(28, 28),
      alignment: Alignment.center,
      allowOverlap: true,
      layerLevel: 5,
      imageCacheKey: 'tarifa_distancia_origen_v1',
    );
  }

  TrufiMarker _marcadorDestino() {
    return TrufiMarker(
      id: 'tarifa-distancia-destino',
      position: destino,
      widget: const Icon(Icons.place_rounded, color: Colors.red, size: 32),
      size: const Size(32, 32),
      alignment: Alignment.topCenter,
      allowOverlap: true,
      layerLevel: 5,
      imageCacheKey: 'tarifa_distancia_destino_v1',
    );
  }

  Widget _dato(IconData icono, String texto) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [Icon(icono, size: 18), const SizedBox(width: 6), Text(texto)],
    );
  }

  String _nombre(String valor, String porDefecto) =>
      valor.trim().isEmpty ? porDefecto : valor.trim();
}
