import 'package:flutter/material.dart';

import 'cambiar_rol_dialog.dart';

class UsuariosLineaDropdown extends StatelessWidget {
  const UsuariosLineaDropdown({
    super.key,
    required this.value,
    required this.lineas,
    required this.onChanged,
  });

  final int? value;
  final List<Map<String, dynamic>> lineas;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final anchoMaximo = (MediaQuery.of(context).size.width - 24)
        .clamp(160.0, double.infinity)
        .toDouble();

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: anchoMaximo),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.grey[900],
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey[700]!),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.filter_list, color: Colors.grey, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value: value,
                  isExpanded: true,
                  hint: const Text(
                    'Filtrar por línea',
                    style: TextStyle(color: Colors.grey, fontSize: 14),
                    overflow: TextOverflow.ellipsis,
                  ),
                  items: [
                    const DropdownMenuItem<int>(
                      value: null,
                      child: Text(
                        'Todas las líneas',
                        style: TextStyle(fontSize: 14),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    ...lineas
                        .where((linea) => idLineaDeFila(linea) != null)
                        .map(
                          (linea) => DropdownMenuItem<int>(
                            value: idLineaDeFila(linea),
                            child: Text(
                              nombreLineaDeFila(linea),
                              style: const TextStyle(fontSize: 14),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                  ],
                  onChanged: onChanged,
                  dropdownColor: Colors.grey[850],
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  icon: const Icon(Icons.arrow_drop_down, color: Colors.grey),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
