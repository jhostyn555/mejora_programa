import 'parada.dart';
import 'punto_control.dart';

class RutaFormDatos {
  final String origenNombre;
  final String destinoNombre;
  final double? latitudOrigen;
  final double? longitudOrigen;
  final double? latitudDestino;
  final double? longitudDestino;
  final List<PuntoControlInput> puntosControl;
  final List<ParadaInput> paradas;
  final List<Map<String, dynamic>> puntosCrudos;

  const RutaFormDatos({
    required this.origenNombre,
    required this.destinoNombre,
    this.latitudOrigen,
    this.longitudOrigen,
    this.latitudDestino,
    this.longitudDestino,
    this.puntosControl = const [],
    this.paradas = const [],
    this.puntosCrudos = const [],
  });

  factory RutaFormDatos.fromRutaLinea(List<Map<String, dynamic>> filas) {
    final ida = filas
        .where((f) => f['sentido'] == 'ida')
        .toList()
        ..sort((a, b) => (a['orden'] as num).compareTo(b['orden'] as num));
    final vuelta = filas
        .where((f) => f['sentido'] == 'vuelta')
        .toList()
        ..sort((a, b) => (a['orden'] as num).compareTo(b['orden'] as num));
    final base = ida.isEmpty ? vuelta : ida;

    Map<String, dynamic> punto(String tipo) {
      return base.firstWhere(
        (f) => f['punto_tipo'] == tipo,
        orElse: () => throw StateError('La ruta no tiene punto $tipo'),
      );
    }

    double? numero(Object? value) => (value as num?)?.toDouble();
    String texto(Map<String, dynamic> fila) =>
        (fila['nombre'] as String?) ?? '';

    final origen = punto('origen');
    final destino = base.lastWhere(
      (f) => f['punto_tipo'] == 'destino',
      orElse: () => throw StateError('La ruta no tiene punto destino'),
    );

    return RutaFormDatos(
      origenNombre: texto(origen),
      destinoNombre: texto(destino),
      latitudOrigen: numero(origen['latitud']),
      longitudOrigen: numero(origen['longitud']),
      latitudDestino: numero(destino['latitud']),
      longitudDestino: numero(destino['longitud']),
      puntosControl: base
          .where((f) => f['punto_tipo'] == 'control')
          .map(
            (f) => PuntoControlInput(
              nombre: texto(f),
              latitud: numero(f['latitud']) ?? 0,
              longitud: numero(f['longitud']) ?? 0,
            ),
          )
          .toList(),
      paradas: base
          .where((f) => f['punto_tipo'] == 'parada')
          .map(
            (f) => ParadaInput(
              nombre: texto(f),
              latitud: numero(f['latitud']) ?? 0,
              longitud: numero(f['longitud']) ?? 0,
            ),
          )
          .toList(),
      puntosCrudos: filas
          .map((f) => Map<String, dynamic>.from(f))
          .toList(growable: false),
    );
  }
}
