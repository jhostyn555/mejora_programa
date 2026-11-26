import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/live_map/rastreo_chofer_service.dart';
import 'package:trufi_core_utils/trufi_core_utils.dart';

class _ProveedorFalso implements ProveedorUbicacionRastreo {
  final _ubicaciones = StreamController<LocationResult>.broadcast();

  @override
  Stream<LocationResult> get ubicaciones => _ubicaciones.stream;

  @override
  Future<bool> iniciar() async => true;

  @override
  Future<void> detener() async {
    await _ubicaciones.close();
  }

  void emitir(double latitud, double longitud) {
    _ubicaciones.add(LocationResult(latitude: latitud, longitude: longitud));
  }
}

class _AccionesFalsas implements AccionesUbicacionChofer {
  final envios = <Map<String, double>>[];
  bool detenido = false;

  @override
  Future<void> actualizarUbicacion(double latitud, double longitud) async {
    envios.add({'latitud': latitud, 'longitud': longitud});
  }

  @override
  Future<void> detenerTracking() async {
    detenido = true;
  }
}

void main() {
  test(
    'envia la primera ubicacion y limita los envios por intervalo',
    () async {
      final proveedor = _ProveedorFalso();
      final acciones = _AccionesFalsas();
      var ahora = DateTime.utc(2026, 11, 25, 12);
      final servicio = RastreoChoferService(
        proveedor: proveedor,
        acciones: acciones,
        ahora: () => ahora,
        intervalo: const Duration(seconds: 10),
      );

      expect(await servicio.iniciar(), isTrue);
      expect(servicio.enCurso, isTrue);

      proveedor.emitir(-17.4, -66.2);
      await Future<void>.delayed(Duration.zero);
      expect(acciones.envios, hasLength(1));

      ahora = ahora.add(const Duration(seconds: 5));
      proveedor.emitir(-17.41, -66.21);
      await Future<void>.delayed(Duration.zero);
      expect(acciones.envios, hasLength(1));

      ahora = ahora.add(const Duration(seconds: 6));
      proveedor.emitir(-17.42, -66.22);
      await Future<void>.delayed(Duration.zero);
      expect(acciones.envios, hasLength(2));
      expect(acciones.envios.last['latitud'], -17.42);

      await servicio.detener();
      expect(acciones.detenido, isTrue);
      expect(servicio.enCurso, isFalse);
    },
  );
}
