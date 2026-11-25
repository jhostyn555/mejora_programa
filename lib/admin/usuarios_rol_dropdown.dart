import 'package:flutter/material.dart';

import '../auth/auth_service.dart';
import 'cambiar_rol_dialog.dart';

class UsuariosRolDropdown extends StatelessWidget {
  const UsuariosRolDropdown({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final AppRole? value;
  final ValueChanged<AppRole?> onChanged;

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
            const Icon(Icons.people_outline, color: Colors.grey, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: DropdownButtonHideUnderline(
                child: DropdownButton<AppRole>(
                  value: value,
                  isExpanded: true,
                  hint: const Text(
                    'Filtrar por rol',
                    style: TextStyle(color: Colors.grey, fontSize: 14),
                    overflow: TextOverflow.ellipsis,
                  ),
                  items: [
                    const DropdownMenuItem<AppRole>(
                      value: null,
                      child: Text(
                        'Todos los roles',
                        style: TextStyle(fontSize: 14),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    for (final rol in rolesAsignablesPorAdmin)
                      DropdownMenuItem<AppRole>(
                        value: rol,
                        child: Text(
                          roleLabel(rol),
                          style: const TextStyle(fontSize: 14),
                          overflow: TextOverflow.ellipsis,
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
