import 'package:flutter/material.dart';

import 'ruta_pago_datos.dart';
import 'tarifa_pago_datos.dart';

class RutaPagoResumen extends StatelessWidget {
  const RutaPagoResumen({
    super.key,
    required this.detalle,
    required this.onVerVehiculos,
    this.esVuelta = false,
    this.onCambiarVuelta,
  });

  final RutaPagoDetalle detalle;
  final VoidCallback onVerVehiculos;
  final bool esVuelta;
  final ValueChanged<bool>? onCambiarVuelta;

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
            if (detalle.tarifa case final tarifa?)
              _TarifaPago(
                tarifa: tarifa,
                esVuelta: esVuelta,
                onCambiarVuelta: onCambiarVuelta,
              )
            else
              Container(
                key: const Key('ruta-pago-tarifa-sin-config'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F5F5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'Tarifa no configurada',
                  style: TextStyle(color: Colors.grey),
                ),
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

class _TarifaPago extends StatelessWidget {
  const _TarifaPago({
    required this.tarifa,
    required this.esVuelta,
    this.onCambiarVuelta,
  });

  final TarifaViaje tarifa;
  final bool esVuelta;
  final ValueChanged<bool>? onCambiarVuelta;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('ruta-pago-tarifa'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFE8F1FF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFBBD6FF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Tarifa estimada',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                tarifa.montoTexto,
                key: const Key('ruta-pago-tarifa-monto'),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${tarifa.detalleTexto} · ${tarifa.origenTexto}',
            key: const Key('ruta-pago-tarifa-detalle'),
            style: const TextStyle(color: Colors.black54, fontSize: 12),
          ),
          if (tarifa.permiteElegirDireccion) ...[
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              key: const Key('ruta-pago-tarifa-direccion'),
              segments: const [
                ButtonSegment(
                  value: false,
                  label: Text('Ida', key: Key('ruta-pago-tarifa-ida')),
                ),
                ButtonSegment(
                  value: true,
                  label: Text('Vuelta', key: Key('ruta-pago-tarifa-vuelta')),
                ),
              ],
              selected: {esVuelta},
              onSelectionChanged: onCambiarVuelta == null
                  ? null
                  : (seleccion) => onCambiarVuelta!(seleccion.first),
            ),
          ],
        ],
      ),
    );
  }
}
