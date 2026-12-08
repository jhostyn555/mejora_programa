// lib/control/utils/connectivity_controller.dart
//
// Controlador de estado de conexion a internet.
//
// Por defecto (sin connectivity_plus), siempre reporta `online = true`.
// Para deteccion real de conexion, instala connectivity_plus con:
//   flutter pub add connectivity_plus
// y reemplaza este archivo por la version comentada al final.

import 'package:flutter/foundation.dart';

/// Notifica cambios de estado de conexion a internet.
class ConnectivityController extends ChangeNotifier {
  ConnectivityController._();
  static final ConnectivityController instance = ConnectivityController._();

  bool _online = true;
  bool get online => _online;

  /// Inicia el monitoreo. Llamar desde main.dart o desde el primer widget.
  void start() {
    _online = true;
    notifyListeners();
  }

  /// Detiene el monitoreo.
  void stop() {}

  /// Marca como offline manualmente (por ejemplo, al capturar un error de red).
  void markOffline() {
    if (_online) {
      _online = false;
      notifyListeners();
    }
  }

  /// Marca como online manualmente (por ejemplo, al recuperar la conexion).
  void markOnline() {
    if (!_online) {
      _online = true;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}

// ============================================================================
// VERSION CON CONNECTIVITY_PLUS (descomentar tras instalar el paquete)
// ============================================================================
//
// Para activar la deteccion real de conexion:
//   1. Ejecuta: flutter pub add connectivity_plus
//   2. Reemplaza TODO el archivo de arriba por esta version:
//
// import 'dart:async';
// import 'package:flutter/foundation.dart';
// import 'package:connectivity_plus/connectivity_plus.dart';
//
// class ConnectivityController extends ChangeNotifier {
//   ConnectivityController._();
//   static final ConnectivityController instance = ConnectivityController._();
//
//   bool _online = true;
//   bool get online => _online;
//   StreamSubscription<List<ConnectivityResult>>? _subscription;
//
//   void start() {
//     _subscription = Connectivity().onConnectivityChanged.listen((results) {
//       final online = results.any((r) =>
//           r == ConnectivityResult.wifi ||
//           r == ConnectivityResult.mobile ||
//           r == ConnectivityResult.ethernet);
//       _online = online;
//       notifyListeners();
//     });
//   }
//
//   void stop() {
//     _subscription?.cancel();
//     _subscription = null;
//   }
//
//   void markOffline() {
//     if (_online) {
//       _online = false;
//       notifyListeners();
//     }
//   }
//
//   void markOnline() {
//     if (!_online) {
//       _online = true;
//       notifyListeners();
//     }
//   }
//
//   @override
//   void dispose() {
//     stop();
//     super.dispose();
//   }
// }
