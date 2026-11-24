import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/admin_service.dart';
import 'package:trufi/admin/parada.dart';
import 'package:trufi/admin/ruta_alterna_store.dart';
import 'package:trufi/admin/ruta_preview.dart';

class FakeRutaAlternaStore implements RutaAlternaStore {
  List<Map<String, dynamic>> lineas = [];
  int idRutaCreada = 77;
  Map<String, dynamic>? rutaRecibida;
  List<Map<String, dynamic>> puntosRecibidos = [];
  Object? errorAlCrear;

  @override
  Future<List<Map<String, dynamic>>> fetchLineasConUbicacion() async => lineas;

  @override
  Future<int> createRutaConPuntos({
    required Map<String, dynamic> ruta,
    required List<Map<String, dynamic>> puntos,
  }) async {
    final error = errorAlCrear;
    if (error != null) throw error;
    rutaRecibida = ruta;
    puntosRecibidos = puntos;
    return idRutaCreada;
  }
}

void main() {
  RutaPreview preview({String? nombreLinea, String? nombreRuta}) =>
      construirRutaPreview(
        nombreLinea: nombreLinea ?? 'MiniBus 270',
        nombreRuta: nombreRuta ?? 'MiniBus 270',
        origenNombre: 'Plaza Tarija',
        destinoNombre: 'Avenida Pantaleón Dalence',
        latitudOrigen: -17.37,
        longitudOrigen: -66.14,
        latitudDestino: -17.39,
        longitudDestino: -66.21,
        descripcion: 'Desvío por bloqueo',
        paradas: const [
          ParadaInput(nombre: 'Parada A', latitud: -17.38, longitud: -66.16),
        ],
      );

  group('AdminService.getLineasConUbicacionParaSelector', () {
    test('mapea nombre y coordenadas desde el store', () async {
      final store = FakeRutaAlternaStore()
        ..lineas = [
          {
            'id_linea': 117,
            'nombre_linea': 'MiniBus 270',
            'origen_nombre': 'Plaza Tarija',
            'destino_nombre': 'Avenida Pantaleón Dalence',
            'latitud_origen': -17.37,
            'longitud_origen': -66.14,
            'latitud_destino': null,
            'longitud_destino': null,
          },
        ];

      final items = await AdminService.instance
          .getLineasConUbicacionParaSelector(store: store);

      expect(items, hasLength(1));
      expect(items.single.idLinea, 117);
      expect(items.single.nombreLinea, 'MiniBus 270');
      expect(items.single.latitudOrigen, -17.37);
      expect(items.single.longitudDestino, isNull);
    });
  });

  group('AdminService.createRutaAlterna', () {
    test(
      'guarda nombre_ruta idéntico al nombre_linea y usa el id_linea elegido',
      () async {
        final store = FakeRutaAlternaStore();

        final idRuta = await AdminService.instance.createRutaAlterna(
          idLinea: 117,
          ruta: preview(),
          store: store,
        );

        expect(idRuta, 77);
        expect(store.rutaRecibida, {
          'id_linea': 117,
          'nombre_ruta': 'MiniBus 270',
          'descripcion_trazado': startsWith('Desvío por bloqueo | Ida:'),
          'activo': true,
        });
        expect(store.puntosRecibidos, hasLength(6));
        expect(
          store.puntosRecibidos.every((row) => row['id_linea'] == 117),
          isTrue,
        );
        expect(
          store.puntosRecibidos.every((row) => !row.containsKey('id_ruta')),
          isTrue,
        );
      },
    );

    test('acepta nombres de línea de hasta 100 caracteres', () async {
      final store = FakeRutaAlternaStore();
      final nombre = 'L' * 90;

      await AdminService.instance.createRutaAlterna(
        idLinea: 117,
        ruta: preview(nombreLinea: nombre, nombreRuta: nombre),
        store: store,
      );

      expect(store.rutaRecibida?['nombre_ruta'], nombre);
    });

    test('propaga el error de la RPC sin compensación', () async {
      final store = FakeRutaAlternaStore()
        ..errorAlCrear = StateError('falló RPC');

      await expectLater(
        AdminService.instance.createRutaAlterna(
          idLinea: 117,
          ruta: preview(),
          store: store,
        ),
        throwsA(isA<StateError>()),
      );
      expect(store.rutaRecibida, isNull);
      expect(store.puntosRecibidos, isEmpty);
    });

    test('rechaza un preview con sufijo en nombreRuta', () async {
      final store = FakeRutaAlternaStore();

      await expectLater(
        AdminService.instance.createRutaAlterna(
          idLinea: 117,
          ruta: preview(nombreRuta: 'MiniBus 270 - Ruta ida/vuelta'),
          store: store,
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(store.rutaRecibida, isNull);
    });
  });
}
