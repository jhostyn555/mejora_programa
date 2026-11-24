import 'package:flutter/material.dart';
import 'linea_dropdown_item.dart';

class RutaAlternaLineaSelector extends StatelessWidget {
  const RutaAlternaLineaSelector({
    super.key,
    required this.lineas,
    required this.onChanged,
    this.seleccionada,
  });

  final List<LineaDropdownItem> lineas;
  final LineaDropdownItem? seleccionada;
  final ValueChanged<LineaDropdownItem?> onChanged;

  @override
  Widget build(BuildContext context) {
    if (lineas.isEmpty) {
      return const Text('No hay líneas disponibles para crear una alterna');
    }
    return DropdownButtonFormField<int>(
      initialValue: seleccionada?.idLinea,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Línea base',
        helperText: 'El nombre y los extremos de la ruta se toman de la línea',
        border: OutlineInputBorder(),
      ),
      hint: const Text('Selecciona una línea'),
      items: [
        for (final linea in lineas)
          DropdownMenuItem<int>(
            value: linea.idLinea,
            child: Text(linea.nombreLinea),
          ),
      ],
      onChanged: (id) {
        if (id == null) {
          onChanged(null);
          return;
        }
        for (final linea in lineas) {
          if (linea.idLinea == id) {
            onChanged(linea);
            return;
          }
        }
      },
    );
  }
}
