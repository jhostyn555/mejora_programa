import 'dart:async';

import 'package:flutter/material.dart';
import 'package:trufi_core_interfaces/trufi_core_interfaces.dart';
import 'package:trufi_core_transport_list/trufi_core_transport_list.dart';

import '../cliente/cliente_registro_service.dart';
import '../cliente/registrar_linea_dialog.dart';
import 'mapa_en_vivo_global.dart';

class LiveMapTransportListTrufiScreen extends TransportListTrufiScreen {
  LiveMapTransportListTrufiScreen({
    super.dataProviderBuilder,
    super.shareBaseUrl,
    super.showStops,
    required this.mapaEnVivo,
  });

  final MapaEnVivoGlobal mapaEnVivo;

  final ClienteRegistroService _registroService = ClienteRegistroService();

  @override
  Widget Function(BuildContext context) get builder => (context) {
    final construir = super.builder;
    final destino = construir(context);
    return Column(
      children: [
        SafeArea(
          bottom: false,
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.route_rounded,
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Rutas por línea y sus asociaciones',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => mostrarRegistrarLineaDialog(
                    context: context,
                    service: _registroService,
                  ),
                  icon: const Icon(Icons.alt_route_rounded),
                  label: const Text('Registrar línea'),
                ),
              ],
            ),
          ),
        ),
        Expanded(child: destino),
      ],
    );
  };

  @override
  List<TrufiSubRoute> get subRoutes => [
    for (final ruta in super.subRoutes)
      TrufiSubRoute(
        path: ruta.path,
        hasOwnAppBar: ruta.hasOwnAppBar,
        builder: (context, params) {
          final destino = ruta.builder(context, params);
          final codigoRuta = params['id'];
          if (codigoRuta == null || codigoRuta.isEmpty) return destino;
          return _RutaEnVivoScope(
            codigoRuta: codigoRuta,
            mapaEnVivo: mapaEnVivo,
            child: destino,
          );
        },
      ),
  ];
}

class _RutaEnVivoScope extends StatefulWidget {
  const _RutaEnVivoScope({
    required this.codigoRuta,
    required this.mapaEnVivo,
    required this.child,
  });

  final String codigoRuta;
  final MapaEnVivoGlobal mapaEnVivo;
  final Widget child;

  @override
  State<_RutaEnVivoScope> createState() => _RutaEnVivoScopeState();
}

class _RutaEnVivoScopeState extends State<_RutaEnVivoScope> {
  @override
  void initState() {
    super.initState();
    unawaited(widget.mapaEnVivo.establecerCodigoRuta(widget.codigoRuta));
  }

  @override
  void didUpdateWidget(covariant _RutaEnVivoScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.codigoRuta != widget.codigoRuta) {
      unawaited(widget.mapaEnVivo.establecerCodigoRuta(widget.codigoRuta));
    }
  }

  @override
  void dispose() {
    unawaited(widget.mapaEnVivo.establecerCodigoRuta(null));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
