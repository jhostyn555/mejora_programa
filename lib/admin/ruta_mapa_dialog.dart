import 'package:flutter/material.dart';
import 'package:trufi/admin/ruta_mapa_datos.dart';
import 'package:trufi/admin/ruta_preview.dart';
import 'package:trufi/control/resumen_mapa_ruta.dart';
import 'package:trufi_core_maps/trufi_core_maps.dart';

const _estiloMapa = 'https://maps.trufi.app/styles/osm-liberty/style.json';

Future<bool?> showRutaMapaDialog({
  required BuildContext context,
  required RutaPreview preview,
  RutaMapaDatos? datos,
  Widget Function(RutaMapaDatos datos)? mapaBuilder,
}) {
  final datosMapa = datos ?? construirDatosMapaRuta(preview);
  return showDialog<bool>(
    context: context,
    builder: (ctx) => RutaMapaDialog(
      preview: preview,
      datos: datosMapa,
      mapaBuilder: mapaBuilder,
    ),
  );
}

class RutaMapaDialog extends StatelessWidget {
  const RutaMapaDialog({
    super.key,
    required this.preview,
    required this.datos,
    this.mapaBuilder,
  });

  final RutaPreview preview;
  final RutaMapaDatos datos;
  final Widget Function(RutaMapaDatos datos)? mapaBuilder;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final altoMapa = (size.height * 0.55).clamp(260.0, 480.0).toDouble();

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 980,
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Vista previa del trazado',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          Text(
                            '${preview.nombreLinea} · ${datos.cantidadPuntos} puntos',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      tooltip: 'Volver a editar',
                      onPressed: () => Navigator.pop(context, false),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    height: altoMapa,
                    child:
                        mapaBuilder?.call(datos) ??
                        TrufiMap(
                          styleString: _estiloMapa,
                          initialCamera: datos.camera,
                          layers: [datos.layer],
                        ),
                  ),
                ),
                const SizedBox(height: 12),
                ResumenMapaRutaView(resumen: calcularResumenMapaRuta(preview)),
                if (datos.cantidadPuntos < 2) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'Se necesitan al menos dos coordenadas válidas para trazar la ruta.',
                    style: TextStyle(color: Colors.deepOrange),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 18,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _Leyenda(color: colorIdaRuta, texto: 'Ida'),
                    _Leyenda(
                      color: colorVueltaRuta,
                      texto: 'Vuelta (sentido inverso)',
                    ),
                    const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 7,
                          backgroundColor: colorCirculoRuta,
                        ),
                        SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Paradas de ida',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.place_rounded,
                          color: colorDestinoRuta,
                          size: 18,
                        ),
                        SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Destino',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => Navigator.pop(context, false),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Volver a editar'),
                    ),
                    FilledButton.icon(
                      onPressed: datos.cantidadPuntos >= 2
                          ? () => Navigator.pop(context, true)
                          : null,
                      icon: const Icon(Icons.check),
                      label: const Text('Usar este trazado'),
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
}

class _Leyenda extends StatelessWidget {
  const _Leyenda({required this.color, required this.texto});

  final Color color;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 26, height: 4, color: color),
        const SizedBox(width: 6),
        Flexible(child: Text(texto, overflow: TextOverflow.ellipsis)),
      ],
    );
  }
}
