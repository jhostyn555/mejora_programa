import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:trufi_core_search_locations/trufi_core_search_locations.dart';

import 'punto_control.dart';

class _Observador {
  _Observador({
    required this.nombre,
    required this.latitud,
    required this.longitud,
    required this.alCambiar,
  });

  final TextEditingController nombre;
  final TextEditingController latitud;
  final TextEditingController longitud;
  final VoidCallback alCambiar;
}

class AutocompletadoNombreService {
  AutocompletadoNombreService({
    required this.reverseGeocoder,
    this.delay = const Duration(milliseconds: 400),
  });

  final SearchLocationService reverseGeocoder;
  final Duration delay;

  final Map<TextEditingController, _Observador> _observadores = {};
  final Map<TextEditingController, Timer> _timers = {};
  final Map<TextEditingController, int> _generaciones = {};
  bool _disposed = false;

  void observar({
    required TextEditingController nombre,
    required TextEditingController latitud,
    required TextEditingController longitud,
  }) {
    if (_disposed) return;

    dejarDeObservar(nombre: nombre);
    final generacion = (_generaciones[nombre] ?? 0) + 1;
    _generaciones[nombre] = generacion;

    void programar() {
      if (_disposed) return;
      _timers.remove(nombre)?.cancel();
      final nuevaGeneracion = (_generaciones[nombre] ?? 0) + 1;
      _generaciones[nombre] = nuevaGeneracion;
      _timers[nombre] = Timer(delay, () {
        _timers.remove(nombre);
        _completar(
          nombre: nombre,
          latitud: latitud,
          longitud: longitud,
          generacion: nuevaGeneracion,
        );
      });
    }

    _observadores[nombre] = _Observador(
      nombre: nombre,
      latitud: latitud,
      longitud: longitud,
      alCambiar: programar,
    );
    latitud.addListener(programar);
    longitud.addListener(programar);
  }

  void dejarDeObservar({required TextEditingController nombre}) {
    final observador = _observadores.remove(nombre);
    if (observador != null) {
      observador.latitud.removeListener(observador.alCambiar);
      observador.longitud.removeListener(observador.alCambiar);
    }
    _timers.remove(nombre)?.cancel();
    _generaciones[nombre] = (_generaciones[nombre] ?? 0) + 1;
  }

  Future<void> _completar({
    required TextEditingController nombre,
    required TextEditingController latitud,
    required TextEditingController longitud,
    required int generacion,
  }) async {
    if (_disposed || _generaciones[nombre] != generacion) return;

    double latitudValor;
    double longitudValor;
    try {
      final lat = parseCoordenada(latitud.text);
      final lng = parseCoordenada(longitud.text);
      if (!esRangoCoordenadas(lat, lng)) return;
      if (nombre.text.trim().isNotEmpty) return;
      latitudValor = lat!;
      longitudValor = lng!;
    } catch (_) {
      return;
    }

    SearchLocation? ubicacion;
    try {
      ubicacion = await reverseGeocoder.reverse(latitudValor, longitudValor);
    } catch (_) {
      return;
    }

    if (_disposed || _generaciones[nombre] != generacion) return;
    if (ubicacion == null) return;

    final texto = ubicacion.displayName.trim();
    if (texto.isEmpty) return;

    try {
      if (nombre.text.trim().isNotEmpty) return;
      nombre.text = texto;
    } catch (_) {
      return;
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;

    for (final observador in _observadores.values) {
      observador.latitud.removeListener(observador.alCambiar);
      observador.longitud.removeListener(observador.alCambiar);
    }
    _observadores.clear();

    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
    _generaciones.clear();
  }
}
