import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' as latlng;
import 'package:trufi/live_map/live_map_controller.dart';
import 'package:trufi/live_map/live_map_state.dart';

class _FuenteFalsa implements FuenteMapaEnVivo {
  final _visibilidad = StreamController<bool>.broadcast();
  final _vehiculos = StreamController<List<VehiculoEnVivo>>.broadcast();
  final _puntos = StreamController<List<PuntoControlEnVivo>>.broadcast();

  @override
  Stream<bool> watchVisibilidad(int idLinea) => _visibilidad.stream;

  @override
  Stream<List<VehiculoEnVivo>> watchVehiculos(int idLinea) => _vehiculos.stream;

  @override
  Stream<List<PuntoControlEnVivo>> watchPuntosControl(int idLinea) =>
      _puntos.stream;

  void emitir({
    required bool visible,
    required List<VehiculoEnVivo> vehiculos,
    required List<PuntoControlEnVivo> puntos,
  }) {
    _visibilidad.add(visible);
    _vehiculos.add(vehiculos);
    _puntos.add(puntos);
  }

  Future<void> close() async {
    await _visibilidad.close();
    await _vehiculos.close();
    await _puntos.close();
  }
}

void main() {
  final ahora = DateTime.now();

  VehiculoEnVivo vehiculo({required int id, required DateTime actualizado}) {
    return VehiculoEnVivo(
      idVehiculo: id,
      idLinea: 7,
      posicion: const latlng.LatLng(-17.4, -66.2),
      actualizadoEn: actualizado,
      activo: true,
      ubicacionActiva: true,
    );
  }

  testWidgets('publica vehiculos y puntos solo cuando la linea es visible', (
    tester,
  ) async {
    final fuente = _FuenteFalsa();
    final estados = <EstadoMapaEnVivo>[];
    final controlador = ControladorMapaEnVivo(fuente);
    final sub = controlador
        .watch(idLinea: 7, ahora: () => ahora)
        .listen(estados.add);
    addTearDown(() async {
      await sub.cancel();
      await fuente.close();
    });

    fuente.emitir(
      visible: false,
      vehiculos: [vehiculo(id: 1, actualizado: ahora)],
      puntos: const [
        PuntoControlEnVivo(
          idPuntoControl: 9,
          nombre: 'Control',
          posicion: latlng.LatLng(-17.41, -66.21),
        ),
      ],
    );
    await tester.pump();

    expect(estados.last.visible, isFalse);
    expect(estados.last.vehiculos, isEmpty);
    expect(estados.last.puntosControl, isEmpty);

    fuente.emitir(
      visible: true,
      vehiculos: [
        vehiculo(id: 1, actualizado: ahora),
        vehiculo(
          id: 2,
          actualizado: ahora.subtract(const Duration(minutes: 5)),
        ),
      ],
      puntos: const [
        PuntoControlEnVivo(
          idPuntoControl: 9,
          nombre: 'Control',
          posicion: latlng.LatLng(-17.41, -66.21),
        ),
      ],
    );
    await tester.pump();

    expect(estados.last.visible, isTrue);
    expect(estados.last.vehiculos.map((v) => v.idVehiculo), [1]);
    expect(estados.last.puntosControl, hasLength(1));
  });
}
