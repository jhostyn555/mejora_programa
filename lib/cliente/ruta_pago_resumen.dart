import 'package:flutter/material.dart';

import 'ruta_pago_datos.dart';

class RutaPagoResumen extends StatelessWidget {
  const RutaPagoResumen({
    super.key,
    required this.detalle,
    required this.onVerVehiculos,
  });

  final RutaPagoDetalle detalle;
  final VoidCallback onVerVehiculos;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('ruta-pago-resumen'),
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        boxShadow: [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 12,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              detalle.nombreRuta,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              '${detalle.origen} → ${detalle.destino}',
              style: const TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                Text('Distancia ${detalle.distanciaTexto}'),
                Text('Paradas: ${detalle.cantidadParadas}'),
                Text('Modo: ${detalle.modo}'),
              ],
            ),
            const SizedBox(height: 12),
            if (detalle.paradas.isEmpty)
              const Text(
                'Sin paradas registradas',
                style: TextStyle(color: Colors.grey),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 180),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: detalle.paradas.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (context, index) => Row(
                    children: [
                      CircleAvatar(radius: 13, child: Text('${index + 1}')),
                      const SizedBox(width: 10),
                      Expanded(child: Text(detalle.paradas[index])),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const Key('ver-vehiculos-button'),
              onPressed: onVerVehiculos,
              icon: const Icon(Icons.directions_bus),
              label: const Text('Ver vehículos en vivo'),
            ),
          ],
        ),
      ),
    );
  }
}
