import 'package:flutter/material.dart';

import 'ruta_preview.dart';
import 'ubicacion_acciones.dart';

/// Fila compacta para capturar un punto de control dentro del formulario
/// de línea. Los controladores los administra el diálogo que lo contiene.
class PuntoControlRow extends StatelessWidget {
  final int numero;
  final TextEditingController nombreCtrl;
  final TextEditingController latCtrl;
  final TextEditingController lngCtrl;
  final VoidCallback? onRemove;
  final bool puedeEliminar;
  final RutaPreview? preview;

  const PuntoControlRow({
    super.key,
    required this.numero,
    required this.nombreCtrl,
    required this.latCtrl,
    required this.lngCtrl,
    required this.onRemove,
    this.puedeEliminar = true,
    this.preview,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Punto de control $numero',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              UbicacionAcciones(
                etiqueta: 'punto de control $numero',
                latCtrl: latCtrl,
                lngCtrl: lngCtrl,
                preview: preview,
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                tooltip: 'Quitar punto de control',
                onPressed: puedeEliminar ? onRemove : null,
              ),
            ],
          ),
          TextField(
            controller: nombreCtrl,
            decoration: const InputDecoration(
              labelText: 'Nombre del punto de control',
              hintText: 'Ej. Peaje de Quillacollo',
              helperText: 'Se completa desde las coordenadas si se deja vacío',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: latCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Latitud',
                    hintText: '-17.3895',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: lngCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Longitud',
                    hintText: '-66.1568',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
