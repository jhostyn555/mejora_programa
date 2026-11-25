import 'package:flutter/material.dart';

import 'historial_cambio_rol.dart';

class HistorialCambioRolList extends StatelessWidget {
  final Future<List<CambioRolHistorial>>? cambios;

  const HistorialCambioRolList({super.key, required this.cambios});

  @override
  Widget build(BuildContext context) {
    final cambiosFuture = cambios;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Cambios de rol',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            if (cambiosFuture == null)
              const Text('No hay cambios de rol registrados')
            else
              FutureBuilder<List<CambioRolHistorial>>(
                future: cambiosFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Text('Error: ${snapshot.error}');
                  }
                  final items = snapshot.data ?? [];
                  if (items.isEmpty) {
                    return const Text('No hay cambios de rol registrados');
                  }
                  return Column(
                    children: items
                        .map(
                          (cambio) => ListTile(
                            leading: const Icon(Icons.swap_horiz),
                            title: Text(
                              '${cambio.rolAnteriorEtiqueta} → ${cambio.rolNuevoEtiqueta}',
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Usuario: ${cambio.usuarioTexto}'),
                                Text('Fecha: ${cambio.fechaTexto}'),
                                Text('Actor: ${cambio.actorTexto}'),
                                if (cambio.motivo.isNotEmpty)
                                  Text('Motivo: ${cambio.motivo}'),
                                if (cambio.detalle.isNotEmpty)
                                  Text('Detalle: ${cambio.detalle}'),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
