// lib/control/widgets/offline_banner.dart
//
// Banner visual que aparece cuando no hay conexion a internet.
// Se coloca arriba de cualquier pantalla que dependa de Supabase.

import 'package:flutter/material.dart';
import '../utils/connectivity_controller.dart';

class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ConnectivityController.instance,
      builder: (context, _) {
        if (ConnectivityController.instance.online) {
          return const SizedBox.shrink();
        }
        return Material(
          color: Colors.orange.shade700,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.cloud_off, color: Colors.white, size: 20),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Sin conexion a internet. Los cambios se guardaran '
                    'localmente y se sincronizaran al recuperar la conexion.',
                    style: TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    // Reintentar: marca online para forzar recarga.
                    // En una version futura, aqui se dispara la cola de sync.
                    ConnectivityController.instance.markOnline();
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
