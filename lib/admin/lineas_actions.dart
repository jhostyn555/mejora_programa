import 'package:flutter/material.dart';

class LineasActions extends StatelessWidget {
  const LineasActions({
    super.key,
    required this.onCrear,
    required this.onCrearRutaAlterna,
  });

  final VoidCallback onCrear;
  final VoidCallback onCrearRutaAlterna;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      children: [
        FilledButton.icon(
          icon: const Icon(Icons.add),
          label: const Text('Crear'),
          onPressed: onCrear,
        ),
        FilledButton.tonalIcon(
          icon: const Icon(Icons.alt_route),
          label: const Text('Ruta alterna'),
          onPressed: onCrearRutaAlterna,
        ),
      ],
    );
  }
}
