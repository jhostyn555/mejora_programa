import 'dart:async';

import 'live_map_state.dart';

abstract class FuenteMapaEnVivo {
  Stream<bool> watchVisibilidad(int idLinea);

  Stream<List<VehiculoEnVivo>> watchVehiculos(int idLinea);

  Stream<List<PuntoControlEnVivo>> watchPuntosControl(int idLinea);
}

class ControladorMapaEnVivo {
  const ControladorMapaEnVivo(this.fuente);

  final FuenteMapaEnVivo fuente;

  Stream<EstadoMapaEnVivo> watch({
    required int idLinea,
    DateTime Function()? ahora,
    Duration frescura = const Duration(minutes: 2),
  }) {
    final controller = StreamController<EstadoMapaEnVivo>();
    final obtenerAhora = ahora ?? DateTime.now;
    bool? visible;
    List<VehiculoEnVivo>? vehiculos;
    List<PuntoControlEnVivo>? puntosControl;
    final suscripciones = <StreamSubscription<dynamic>>[];

    void publicar() {
      if (visible == null || vehiculos == null || puntosControl == null) return;
      if (controller.isClosed) return;
      controller.add(
        EstadoMapaEnVivo(
          visible: visible!,
          vehiculos: visible!
              ? vehiculosParaMostrar(
                  vehiculos!,
                  idLinea: idLinea,
                  ahora: obtenerAhora(),
                  frescura: frescura,
                )
              : const [],
          puntosControl: visible!
              ? List<PuntoControlEnVivo>.unmodifiable(puntosControl!)
              : const [],
        ),
      );
    }

    controller.onListen = () {
      suscripciones.add(
        fuente.watchVisibilidad(idLinea).listen((valor) {
          visible = valor;
          publicar();
        }, onError: controller.addError),
      );
      suscripciones.add(
        fuente.watchVehiculos(idLinea).listen((valor) {
          vehiculos = valor;
          publicar();
        }, onError: controller.addError),
      );
      suscripciones.add(
        fuente.watchPuntosControl(idLinea).listen((valor) {
          puntosControl = valor;
          publicar();
        }, onError: controller.addError),
      );
    };
    controller.onCancel = () async {
      for (final suscripcion in suscripciones) {
        await suscripcion.cancel();
      }
    };

    return controller.stream;
  }
}
