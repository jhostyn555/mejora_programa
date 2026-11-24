import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/autocompletado_nombre_service.dart';
import 'package:trufi_core_search_locations/trufi_core_search_locations.dart';

class _FakeSearchLocationService implements SearchLocationService {
  final List<(double, double)> llamadas = [];
  final Map<String, SearchLocation> respuestas = {};
  Completer<SearchLocation?>? respuestaPendiente;
  bool fallar = false;

  @override
  Future<List<SearchLocation>> search(String query) async => const [];

  @override
  Future<SearchLocation?> reverse(double latitude, double longitude) async {
    llamadas.add((latitude, longitude));
    if (fallar) throw StateError('sin red');
    final pendiente = respuestaPendiente;
    if (pendiente != null) return pendiente.future;
    return respuestas['${latitude.toStringAsFixed(6)},${longitude.toStringAsFixed(6)}'];
  }

  @override
  void dispose() {}
}

void main() {
  const espera = Duration(milliseconds: 40);

  SearchLocation location(String nombre) => SearchLocation(
    id: 'osm_1',
    displayName: nombre,
    latitude: -17.3734399,
    longitude: -66.143066,
  );

  Future<void> avanzar() => Future<void>.delayed(espera);

  test(
    'llena el nombre desde las coordenadas cuando el campo está vacío',
    () async {
      final fake = _FakeSearchLocationService()
        ..respuestas['-17.373440,-66.143066'] = location('Plaza Tarija');
      final service = AutocompletadoNombreService(
        reverseGeocoder: fake,
        delay: const Duration(milliseconds: 10),
      );
      addTearDown(service.dispose);

      final nombre = TextEditingController();
      final lat = TextEditingController();
      final lng = TextEditingController();
      addTearDown(nombre.dispose);
      addTearDown(lat.dispose);
      addTearDown(lng.dispose);

      service.observar(nombre: nombre, latitud: lat, longitud: lng);
      lat.text = '-17.3734399';
      lng.text = '-66.143066';

      await avanzar();

      expect(nombre.text, 'Plaza Tarija');
      expect(fake.llamadas, [(-17.3734399, -66.143066)]);
    },
  );

  test('no sobrescribe un nombre escrito por el usuario', () async {
    final fake = _FakeSearchLocationService()
      ..respuestas['-17.373440,-66.143066'] = location('Plaza Tarija');
    final service = AutocompletadoNombreService(
      reverseGeocoder: fake,
      delay: const Duration(milliseconds: 10),
    );
    addTearDown(service.dispose);

    final nombre = TextEditingController(text: 'Nombre manual');
    final lat = TextEditingController();
    final lng = TextEditingController();
    addTearDown(nombre.dispose);
    addTearDown(lat.dispose);
    addTearDown(lng.dispose);

    service.observar(nombre: nombre, latitud: lat, longitud: lng);
    lat.text = '-17.3734399';
    lng.text = '-66.143066';

    await avanzar();

    expect(nombre.text, 'Nombre manual');
    expect(fake.llamadas, isEmpty);
  });

  test('ignora coordenadas incompletas o fuera de rango', () async {
    final fake = _FakeSearchLocationService()
      ..respuestas['-17.373440,-66.143066'] = location('Plaza Tarija');
    final service = AutocompletadoNombreService(
      reverseGeocoder: fake,
      delay: const Duration(milliseconds: 10),
    );
    addTearDown(service.dispose);

    final nombre = TextEditingController();
    final lat = TextEditingController();
    final lng = TextEditingController();
    addTearDown(nombre.dispose);
    addTearDown(lat.dispose);
    addTearDown(lng.dispose);

    service.observar(nombre: nombre, latitud: lat, longitud: lng);
    lat.text = '-17.3734399';
    await avanzar();
    expect(fake.llamadas, isEmpty);

    lat.text = '100';
    lng.text = '-66.143066';
    await avanzar();

    expect(nombre.text, isEmpty);
    expect(fake.llamadas, isEmpty);
  });

  test('usa solo el último par de coordenadas tras cambios rápidos', () async {
    final fake = _FakeSearchLocationService()
      ..respuestas['-17.389500,-66.156800'] = location(
        'Plaza 14 de Septiembre',
      );
    final service = AutocompletadoNombreService(
      reverseGeocoder: fake,
      delay: const Duration(milliseconds: 10),
    );
    addTearDown(service.dispose);

    final nombre = TextEditingController();
    final lat = TextEditingController();
    final lng = TextEditingController();
    addTearDown(nombre.dispose);
    addTearDown(lat.dispose);
    addTearDown(lng.dispose);

    service.observar(nombre: nombre, latitud: lat, longitud: lng);
    lat.text = '-17.3734399';
    lng.text = '-66.143066';
    lat.text = '-17.3895';
    lng.text = '-66.1568';

    await avanzar();

    expect(nombre.text, 'Plaza 14 de Septiembre');
    expect(fake.llamadas, [(-17.3895, -66.1568)]);
  });

  test('no falla si el reverse geocoder no responde', () async {
    final fake = _FakeSearchLocationService()..fallar = true;
    final service = AutocompletadoNombreService(
      reverseGeocoder: fake,
      delay: const Duration(milliseconds: 10),
    );
    addTearDown(service.dispose);

    final nombre = TextEditingController();
    final lat = TextEditingController();
    final lng = TextEditingController();
    addTearDown(nombre.dispose);
    addTearDown(lat.dispose);
    addTearDown(lng.dispose);

    service.observar(nombre: nombre, latitud: lat, longitud: lng);
    lat.text = '-17.3734399';
    lng.text = '-66.143066';

    await avanzar();

    expect(nombre.text, isEmpty);
    expect(fake.llamadas, hasLength(1));
  });

  test('dispose cancela una búsqueda pendiente', () async {
    final fake = _FakeSearchLocationService()
      ..respuestas['-17.373440,-66.143066'] = location('Plaza Tarija');
    final service = AutocompletadoNombreService(
      reverseGeocoder: fake,
      delay: const Duration(milliseconds: 20),
    );

    final nombre = TextEditingController();
    final lat = TextEditingController();
    final lng = TextEditingController();
    addTearDown(nombre.dispose);
    addTearDown(lat.dispose);
    addTearDown(lng.dispose);

    service.observar(nombre: nombre, latitud: lat, longitud: lng);
    lat.text = '-17.3734399';
    lng.text = '-66.143066';
    service.dispose();

    await avanzar();

    expect(nombre.text, isEmpty);
    expect(fake.llamadas, isEmpty);
  });

  test('ignora una respuesta que llega después de dispose', () async {
    final pendiente = Completer<SearchLocation?>();
    final fake = _FakeSearchLocationService()..respuestaPendiente = pendiente;
    final service = AutocompletadoNombreService(
      reverseGeocoder: fake,
      delay: const Duration(milliseconds: 10),
    );

    final nombre = TextEditingController();
    final lat = TextEditingController();
    final lng = TextEditingController();
    addTearDown(nombre.dispose);
    addTearDown(lat.dispose);
    addTearDown(lng.dispose);

    service.observar(nombre: nombre, latitud: lat, longitud: lng);
    lat.text = '-17.3734399';
    lng.text = '-66.143066';

    await avanzar();
    expect(fake.llamadas, hasLength(1));

    service.dispose();
    pendiente.complete(location('Plaza Tarija'));
    await avanzar();

    expect(nombre.text, isEmpty);
  });

  test('observar dos veces no duplica la búsqueda', () async {
    final fake = _FakeSearchLocationService()
      ..respuestas['-17.373440,-66.143066'] = location('Plaza Tarija');
    final service = AutocompletadoNombreService(
      reverseGeocoder: fake,
      delay: const Duration(milliseconds: 10),
    );
    addTearDown(service.dispose);

    final nombre = TextEditingController();
    final lat = TextEditingController();
    final lng = TextEditingController();
    addTearDown(nombre.dispose);
    addTearDown(lat.dispose);
    addTearDown(lng.dispose);

    service.observar(nombre: nombre, latitud: lat, longitud: lng);
    service.observar(nombre: nombre, latitud: lat, longitud: lng);
    lat.text = '-17.3734399';
    lng.text = '-66.143066';

    await avanzar();

    expect(nombre.text, 'Plaza Tarija');
    expect(fake.llamadas, hasLength(1));
  });

  test('dejarDeObservar cancela la búsqueda de una fila removida', () async {
    final fake = _FakeSearchLocationService()
      ..respuestas['-17.373440,-66.143066'] = location('Plaza Tarija');
    final service = AutocompletadoNombreService(
      reverseGeocoder: fake,
      delay: const Duration(milliseconds: 20),
    );
    addTearDown(service.dispose);

    final nombre = TextEditingController();
    final lat = TextEditingController();
    final lng = TextEditingController();
    addTearDown(nombre.dispose);
    addTearDown(lat.dispose);
    addTearDown(lng.dispose);

    service.observar(nombre: nombre, latitud: lat, longitud: lng);
    lat.text = '-17.3734399';
    lng.text = '-66.143066';
    service.dejarDeObservar(nombre: nombre);

    await avanzar();

    expect(nombre.text, isEmpty);
    expect(fake.llamadas, isEmpty);
  });

  test(
    'no sobrescribe un nombre escrito mientras la respuesta está en vuelo',
    () async {
      final pendiente = Completer<SearchLocation?>();
      final fake = _FakeSearchLocationService()..respuestaPendiente = pendiente;
      final service = AutocompletadoNombreService(
        reverseGeocoder: fake,
        delay: const Duration(milliseconds: 10),
      );
      addTearDown(service.dispose);

      final nombre = TextEditingController();
      final lat = TextEditingController();
      final lng = TextEditingController();
      addTearDown(nombre.dispose);
      addTearDown(lat.dispose);
      addTearDown(lng.dispose);

      service.observar(nombre: nombre, latitud: lat, longitud: lng);
      lat.text = '-17.3734399';
      lng.text = '-66.143066';

      await avanzar();
      expect(fake.llamadas, hasLength(1));

      nombre.text = 'Nombre manual';
      pendiente.complete(location('Plaza Tarija'));
      await avanzar();

      expect(nombre.text, 'Nombre manual');
    },
  );

  test(
    'no lanza si los controllers se disponen antes de la respuesta',
    () async {
      final pendiente = Completer<SearchLocation?>();
      final fake = _FakeSearchLocationService()..respuestaPendiente = pendiente;
      final service = AutocompletadoNombreService(
        reverseGeocoder: fake,
        delay: const Duration(milliseconds: 10),
      );

      final nombre = TextEditingController();
      final lat = TextEditingController();
      final lng = TextEditingController();

      service.observar(nombre: nombre, latitud: lat, longitud: lng);
      lat.text = '-17.3734399';
      lng.text = '-66.143066';

      await avanzar();
      expect(fake.llamadas, hasLength(1));

      service.dispose();
      nombre.dispose();
      lat.dispose();
      lng.dispose();

      final errores = <Object>[];
      await runZonedGuarded(() async {
        pendiente.complete(location('Plaza Tarija'));
        await avanzar();
      }, (error, _) => errores.add(error));

      expect(errores, isEmpty);
    },
  );
}
