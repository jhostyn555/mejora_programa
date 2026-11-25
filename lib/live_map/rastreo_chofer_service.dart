import 'dart:async';

import 'package:trufi_core_utils/trufi_core_utils.dart';

abstract class ProveedorUbicacionRastreo {
  Stream<LocationResult> get ubicaciones;

  Future<bool> iniciar();

  Future<void> detener();
}

abstract class AccionesUbicacionChofer {
  Future<void> actualizarUbicacion(double latitud, double longitud);

  Future<void> detenerTracking();
}

class RastreoChoferService {
  RastreoChoferService({
    required this.proveedor,
    required this.acciones,
    this.intervalo = const Duration(seconds: 10),
    DateTime Function()? ahora,
    this.onError,
  }) : _ahora = ahora ?? DateTime.now;

  final ProveedorUbicacionRastreo proveedor;
  final AccionesUbicacionChofer acciones;
  final Duration intervalo;
  final void Function(Object error)? onError;
  final DateTime Function() _ahora;

  StreamSubscription<LocationResult>? _suscripcion;
  DateTime? _ultimoEnvio;
  bool _iniciado = false;

  bool get enCurso => _iniciado;

  Future<bool> iniciar() async {
    if (_iniciado) return true;
    final iniciado = await proveedor.iniciar();
    if (!iniciado) return false;
    _ultimoEnvio = null;
    _iniciado = true;
    _suscripcion = proveedor.ubicaciones.listen(_alRecibirUbicacion);
    return true;
  }

  Future<void> detener() async {
    await _suscripcion?.cancel();
    _suscripcion = null;
    await proveedor.detener();
    if (_iniciado) await acciones.detenerTracking();
    _iniciado = false;
    _ultimoEnvio = null;
  }

  void _alRecibirUbicacion(LocationResult ubicacion) {
    final ahora = _ahora();
    if (_ultimoEnvio != null && ahora.difference(_ultimoEnvio!) < intervalo) {
      return;
    }
    _ultimoEnvio = ahora;
    _enviar(ubicacion.latitude, ubicacion.longitude);
  }

  Future<void> _enviar(double latitud, double longitud) async {
    try {
      await acciones.actualizarUbicacion(latitud, longitud);
    } catch (e) {
      onError?.call(e);
    }
  }
}

class ProveedorUbicacionTrufi implements ProveedorUbicacionRastreo {
  ProveedorUbicacionTrufi({LocationService? service})
    : _service = service ?? LocationService();

  final LocationService _service;
  final StreamController<LocationResult> _controller =
      StreamController<LocationResult>.broadcast();
  bool _escuchando = false;

  @override
  Stream<LocationResult> get ubicaciones => _controller.stream;

  @override
  Future<bool> iniciar() async {
    var estado = await _service.checkPermission();
    if (estado != LocationPermissionStatus.granted) {
      estado = await _service.requestPermission();
    }
    if (estado != LocationPermissionStatus.granted) return false;

    final iniciado = await _service.startTracking();
    if (!iniciado) return false;
    if (!_escuchando) {
      _service.addListener(_notificar);
      _escuchando = true;
    }
    _notificar();
    return true;
  }

  @override
  Future<void> detener() async {
    if (_escuchando) {
      _service.removeListener(_notificar);
      _escuchando = false;
    }
    await _service.stopTracking();
  }

  void _notificar() {
    final ubicacion = _service.currentLocation;
    if (ubicacion != null && !_controller.isClosed) _controller.add(ubicacion);
  }
}
