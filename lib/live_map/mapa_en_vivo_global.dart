import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:trufi_core_maps/trufi_core_maps.dart';

import 'live_map_controller.dart';
import 'live_map_engine_wrapper.dart';
import 'live_map_layer.dart';
import 'live_map_source.dart';
import 'live_map_state.dart';

class MapaEnVivoGlobal implements ProveedorCapaMapaEnVivo {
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
    await _suscripcion?.cancel();
    _suscripcion = null;
    _timer?.cancel();
    _timer = null;
    _codigoRuta = codigo;
    _idLinea = null;
    _estado = const EstadoMapaEnVivo();
    _fotograma.value = 0;
    if (codigo == null || codigo.isEmpty) return;

    try {
      final rutas = await _source.listarMapeosRutas();
      final idLinea = idLineaParaCodigoRuta(codigo, rutas);
      if (idLinea == null || _codigoRuta != codigo) return;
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
    } catch (_) {
      _estado = const EstadoMapaEnVivo();
    }
  }

  void dispose() {
    _suscripcion?.cancel();
    _suscripcion = null;
    _timer?.cancel();
    _timer = null;
    _fotograma.dispose();
  }
}
