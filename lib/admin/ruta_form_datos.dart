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
    final ida = filas.where((f) => f['sentido'] == 'ida').toList()
      ..sort((a, b) => (a['orden'] as num).compareTo(b['orden'] as num));
    final vuelta = filas.where((f) => f['sentido'] == 'vuelta').toList()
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

  factory RutaFormDatos.fromParadasPrograma({
    required List<ParadaInput> paradas,
    required String origenNombre,
    required String destinoNombre,
    required double? latitudOrigen,
    required double? longitudOrigen,
    required double? latitudDestino,
    required double? longitudDestino,
  }) {
    if (paradas.isEmpty) {
      throw StateError('El programa no tiene paradas para esta línea');
    }
    if (origenNombre.trim().isEmpty ||
        destinoNombre.trim().isEmpty ||
        latitudOrigen == null ||
        longitudOrigen == null ||
        latitudDestino == null ||
        longitudDestino == null) {
      throw StateError('La línea no tiene origen y destino configurados');
    }
    return RutaFormDatos(
      origenNombre: origenNombre,
      destinoNombre: destinoNombre,
      latitudOrigen: latitudOrigen,
      longitudOrigen: longitudOrigen,
      latitudDestino: latitudDestino,
      longitudDestino: longitudDestino,
      paradas: List.unmodifiable(paradas),
    );
  }

  RutaFormDatos copyWith({List<ParadaInput>? paradas}) {
    return RutaFormDatos(
      origenNombre: origenNombre,
      destinoNombre: destinoNombre,
      latitudOrigen: latitudOrigen,
      longitudOrigen: longitudOrigen,
      latitudDestino: latitudDestino,
      longitudDestino: longitudDestino,
      puntosControl: puntosControl,
      paradas: paradas ?? this.paradas,
      puntosCrudos: puntosCrudos,
    );
  }
}

List<ParadaInput> combinarParadasRutaConPrograma({
  required List<ParadaInput> paradasRuta,
  required List<ParadaInput> paradasPrograma,
}) {
  final vistas = <String>{};
  final resultado = <ParadaInput>[];
  for (final parada in [...paradasPrograma, ...paradasRuta]) {
    final clave =
        '${parada.nombre.trim().toLowerCase()}|'
        '${parada.latitud.toStringAsFixed(6)}|'
        '${parada.longitud.toStringAsFixed(6)}';
    if (vistas.add(clave)) resultado.add(parada);
  }
  return List<ParadaInput>.unmodifiable(resultado);
}
