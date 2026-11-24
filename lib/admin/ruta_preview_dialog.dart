import 'package:flutter/material.dart';

import 'ruta_preview.dart';

Future<bool?> showRutaPreviewDialog({
  required BuildContext context,
  required RutaPreview preview,
}) {
  return showDialog<bool>(
    context: context,
    builder: (ctx) {
      final size = MediaQuery.sizeOf(ctx);
      return AlertDialog(
        title: const Text('Vista previa de la ruta'),
        content: SizedBox(
          width: double.maxFinite,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: size.height * 0.65),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    preview.nombreRuta,
                    style: Theme.of(ctx).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(preview.descripcionTrazado),
                  const SizedBox(height: 16),
                  _seccion(ctx, 'Ida', preview.ida),
                  const SizedBox(height: 12),
                  _seccion(ctx, 'Vuelta', preview.vuelta),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Editar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmar'),
          ),
        ],
      );
    },
  );
}

Widget _seccion(BuildContext context, String titulo, List<RutaPunto> puntos) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(titulo, style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 4),
      for (final entry in puntos.asMap().entries)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 14,
                child: Text(
                  '${entry.key + 1}',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(entry.value.nombre),
                    Text(
                      '${_etiqueta(entry.value.tipo)} · ${_coordenadas(entry.value)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

String _etiqueta(RutaPuntoTipo tipo) {
  switch (tipo) {
    case RutaPuntoTipo.origen:
      return 'Origen';
    case RutaPuntoTipo.parada:
      return 'Parada';
    case RutaPuntoTipo.destino:
      return 'Destino';
    case RutaPuntoTipo.control:
      return 'Control';
  }
}

String _coordenadas(RutaPunto punto) {
  final lat = punto.latitud;
  final lng = punto.longitud;
  if (lat == null || lng == null) return 'Sin coordenadas';
  return '${lat.toStringAsFixed(6)}, ${lng.toStringAsFixed(6)}';
}
