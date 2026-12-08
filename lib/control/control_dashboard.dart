// lib/control/control_dashboard.dart
//
// Pantalla principal de la Vista del Control.
//
// Reemplaza al ControlView minimalista que estaba dentro de lib/auth/views.dart.
// Esta nueva versión añade:
//   - Pestaña "Mapa" con vehículos en vivo (realtime) y rutas dibujadas.
//   - Pestaña "Avisos" para publicar avisos.
//   - Pestaña "Historial" de viajes de las líneas gestionadas.
//   - Pestaña "Resumen" con dashboard de métricas y auto-refresh.
//   - Buscador de choferes.
//
// No toca lib/auth/**, lib/services/** ni supabase/**. Toda la lógica nueva
// vive bajo lib/control/**.

import 'package:flutter/material.dart';

import 'tabs/control_summary_tab.dart';
import 'tabs/control_map_tab.dart';
import 'tabs/control_lines_tab.dart';
import 'tabs/control_vehicles_tab.dart';
import 'tabs/control_choferes_tab.dart';
import 'tabs/control_fines_tab.dart';
import 'tabs/control_avisos_tab.dart';
import 'tabs/control_history_tab.dart';
import 'tabs/control_calificaciones_tab.dart';
import 'tabs/control_diagnostico_tab.dart';
import 'widgets/offline_banner.dart';
import 'utils/connectivity_controller.dart';

/// Dashboard principal del rol Control.
///
/// Para usarlo, sustituye en tu punto de entrada (role_home.dart o donde
/// instancies ControlView) la referencia:
///
///   ControlView()  ->  ControlDashboard()
///
/// y actualiza el import:
///
///   import 'views.dart';
/// ->
///   import '../control/control_dashboard.dart';
class ControlDashboard extends StatefulWidget {
  const ControlDashboard({super.key});

  @override
  State<ControlDashboard> createState() => _ControlDashboardState();
}

class _ControlDashboardState extends State<ControlDashboard> {
  @override
  void initState() {
    super.initState();
    // Inicia el monitoreo de conexion a internet.
    ConnectivityController.instance.start();
  }

  @override
  void dispose() {
    ConnectivityController.instance.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 10,
      child: Column(
        children: [
          const OfflineBanner(),
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Panel de control de líneas',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          const TabBar(
            isScrollable: true,
            tabs: [
              Tab(icon: Icon(Icons.dashboard), text: 'Resumen'),
              Tab(icon: Icon(Icons.map), text: 'Mapa'),
              Tab(icon: Icon(Icons.alt_route), text: 'Líneas'),
              Tab(icon: Icon(Icons.directions_bus), text: 'Vehículos'),
              Tab(icon: Icon(Icons.people_alt), text: 'Choferes'),
              Tab(icon: Icon(Icons.gavel), text: 'Multas'),
              Tab(icon: Icon(Icons.campaign), text: 'Avisos'),
              Tab(icon: Icon(Icons.history), text: 'Historial'),
              Tab(icon: Icon(Icons.star), text: 'Calificaciones'),
              Tab(icon: Icon(Icons.network_check), text: 'Diagnóstico'),
            ],
          ),
          const Expanded(
            child: TabBarView(
              children: [
                ControlSummaryTab(),
                ControlMapTab(),
                ControlLinesTab(),
                ControlVehiclesTab(),
                ControlChoferesTab(),
                ControlFinesTab(),
                ControlAvisosTab(),
                ControlHistoryTab(),
                ControlCalificacionesTab(),
                ControlDiagnosticoTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
