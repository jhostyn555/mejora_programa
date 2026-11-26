import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:trufi_core_maps/trufi_core_maps.dart';

import 'live_map_controller.dart';
import 'live_map_engine_wrapper.dart';
import 'live_map_layer.dart';
import 'live_map_source.dart';
import 'live_map_state.dart';

abstract class MapaEnVivoPago {
  ValueListenable<int> get fotograma;

  EstadoMapaEnVivo get estado;

  Future<void> establecerIdLinea(int? idLinea);

  void dispose();
}

class MapaEnVivoGlobal implements ProveedorCapaMapaEnVivo, MapaEnVivoPago {
  MapaEnVivoGlobal({
    SupabaseLiveMapSource? source,
    this.intervaloAnimacion = const Duration(milliseconds: 220),
  }) : _source = source ?? SupabaseLiveMapSource();

  final SupabaseLiveMapSource _source;
  final Duration intervaloAnimacion;
  final ValueNotifier<int> _fotograma = ValueNotifier<int>(0);

  String? _codigoRuta;
  int? _idLinea;
  EstadoMapaEnVivo _estado = const EstadoMapaEnVivo();
  StreamSubscription<EstadoMapaEnVivo>? _suscripcion;
  Timer? _timer;

  @override
  ValueListenable<int> get fotograma => _fotograma;

  String? get codigoRuta => _codigoRuta;

  int? get idLinea => _idLinea;

  @override
  EstadoMapaEnVivo get estado => _estado;

  @override
  TrufiLayer capa() {
    return construirCapaMapaEnVivo(
      estado: _estado,
      fotograma: _fotograma.value,
    );
  }

  Future<void> establecerCodigoRuta(String? codigoRuta) async {
    final codigo = codigoRuta?.trim();
    if (codigo == _codigoRuta) return;
    _codigoRuta = codigo;
    await _reiniciar();
    if (codigo == null || codigo.isEmpty) return;

    try {
      final rutas = await _source.listarMapeosRutas();
      final idLinea = idLineaParaCodigoRuta(codigo, rutas);
      if (idLinea == null || _codigoRuta != codigo) return;
      _escucharLinea(idLinea);
    } catch (_) {
      _estado = const EstadoMapaEnVivo();
    }
  }

  /// Muestra en tiempo real los vehículos de una línea elegida directamente
  /// (por ejemplo desde el flujo de métodos de pago del cliente).
  @override
  Future<void> establecerIdLinea(int? idLinea) async {
    await _reiniciar();
    _idLinea = idLinea;
    if (idLinea == null) return;
    _escucharLinea(idLinea);
  }

  Future<void> _reiniciar() async {
    await _suscripcion?.cancel();
    _suscripcion = null;
    _timer?.cancel();
    _timer = null;
    _idLinea = null;
    _estado = const EstadoMapaEnVivo();
    _fotograma.value = 0;
  }

  void _escucharLinea(int idLinea) {
    _idLinea = idLinea;
    final controlador = ControladorMapaEnVivo(_source);
    _suscripcion = controlador
        .watch(idLinea: idLinea)
        .listen(
          (estado) => _estado = estado,
          onError: (_) => _estado = const EstadoMapaEnVivo(),
        );
    _timer = Timer.periodic(intervaloAnimacion, (_) {
      _fotograma.value = (_fotograma.value + 1) % 4;
    });
  }

  @override
  void dispose() {
    _suscripcion?.cancel();
    _suscripcion = null;
    _timer?.cancel();
    _timer = null;
    _fotograma.dispose();
  }
}
