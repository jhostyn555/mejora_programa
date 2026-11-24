import 'parada.dart';
import 'punto_control.dart';

const maxNombreLineaConRuta = 82;
const maxNombreRutaAlterna = 100;

enum RutaSentido { ida, vuelta }

enum RutaPuntoTipo { origen, parada, destino, control }

class RutaPunto {
  final RutaPuntoTipo tipo;
  final String nombre;
  final double? latitud;
  final double? longitud;

  const RutaPunto({
    required this.tipo,
    required this.nombre,
    this.latitud,
    this.longitud,
  });

  Map<String, dynamic> toRow({
    int? idRuta,
    required int idLinea,
    required RutaSentido sentido,
    required int orden,
  }) {
    return {
      'id_ruta': ?idRuta,
      'id_linea': idLinea,
      'sentido': sentido.name,
      'orden': orden,
      'punto_tipo': tipo.name,
      'nombre': nombre,
      'latitud': latitud,
      'longitud': longitud,
    };
  }
}

class RutaPreview {
  final String nombreLinea;
  final String nombreRuta;
  final String origenNombre;
  final String destinoNombre;
  final double? latitudOrigen;
  final double? longitudOrigen;
  final double? latitudDestino;
  final double? longitudDestino;
  final List<ParadaInput> paradas;
  final List<RutaPunto> ida;
  final List<RutaPunto> vuelta;
  final List<RutaPunto> puntosControl;
  final String descripcionTrazado;
  final List<Map<String, dynamic>>? puntosCrudos;

  const RutaPreview({
    required this.nombreLinea,
    required this.nombreRuta,
    required this.origenNombre,
    required this.destinoNombre,
    this.latitudOrigen,
    this.longitudOrigen,
    this.latitudDestino,
    this.longitudDestino,
    required this.paradas,
    required this.ida,
    required this.vuelta,
    this.puntosControl = const [],
    required this.descripcionTrazado,
    this.puntosCrudos,
  });

  List<Map<String, dynamic>> toRows({int? idRuta, required int idLinea}) {
    final crudos = puntosCrudos;
    if (crudos != null && crudos.isNotEmpty) {
      return crudos
          .map(
            (p) => {
              'id_ruta': idRuta ?? p['id_ruta'],
              'id_linea': idLinea,
              'sentido': p['sentido'],
              'orden': p['orden'],
              'punto_tipo': p['punto_tipo'],
              'nombre': p['nombre'],
              'latitud': p['latitud'],
              'longitud': p['longitud'],
            },
          )
          .toList(growable: false);
    }

    final rows = <Map<String, dynamic>>[];
    for (final entry in ida.asMap().entries) {
      rows.add(
        entry.value.toRow(
          idRuta: idRuta,
          idLinea: idLinea,
          sentido: RutaSentido.ida,
          orden: entry.key + 1,
        ),
      );
    }
    for (final entry in vuelta.asMap().entries) {
      rows.add(
        entry.value.toRow(
          idRuta: idRuta,
          idLinea: idLinea,
          sentido: RutaSentido.vuelta,
          orden: entry.key + 1,
        ),
      );
    }
    return rows;
  }
}

String? validarRutaPreview({
  required String nombreLinea,
  required String origenNombre,
  required String destinoNombre,
  required List<ParadaInput> paradas,
  int maxNombreLinea = maxNombreLineaConRuta,
}) {
  if (nombreLinea.trim().isEmpty) {
    return 'El nombre de la línea es obligatorio';
  }
  if (nombreLinea.trim().length > maxNombreLinea) {
    return 'El nombre de la línea no puede superar $maxNombreLinea caracteres';
  }
  if (origenNombre.trim().isEmpty || destinoNombre.trim().isEmpty) {
    return 'Debe registrar el punto de ida y el de vuelta';
  }
  final errorParadas = validarParadas(paradas);
  if (errorParadas != null) return errorParadas;
  for (final parada in paradas) {
    final error = validarTextoParada(
      nombre: parada.nombre,
      latitud: parada.latitud.toString(),
      longitud: parada.longitud.toString(),
    );
    if (error != null) return error;
  }
  return null;
}

RutaPreview construirRutaPreview({
  required String nombreLinea,
  required String origenNombre,
  required String destinoNombre,
  double? latitudOrigen,
  double? longitudOrigen,
  double? latitudDestino,
  double? longitudDestino,
  required List<ParadaInput> paradas,
  String? nombreRuta,
  List<PuntoControlInput> puntosControl = const [],
  String? descripcion,
}) {
  final nombre = nombreLinea.trim();
  final origen = origenNombre.trim();
  final destino = destinoNombre.trim();
  final paradasOrdenadas = List<ParadaInput>.unmodifiable(paradas);
  final puntosControlOrdenados = List<PuntoControlInput>.unmodifiable(
    puntosControl,
  );

  final origenPunto = RutaPunto(
    tipo: RutaPuntoTipo.origen,
    nombre: origen,
    latitud: latitudOrigen,
    longitud: longitudOrigen,
  );
  final destinoPunto = RutaPunto(
    tipo: RutaPuntoTipo.destino,
    nombre: destino,
    latitud: latitudDestino,
    longitud: longitudDestino,
  );
  final paradasIda = [
    for (final parada in paradasOrdenadas)
      RutaPunto(
        tipo: RutaPuntoTipo.parada,
        nombre: parada.nombre.trim(),
        latitud: parada.latitud,
        longitud: parada.longitud,
      ),
  ];
  final paradasVuelta = List<RutaPunto>.from(paradasIda).reversed.toList();
  final controlesIda = [
    for (final punto in puntosControlOrdenados)
      RutaPunto(
        tipo: RutaPuntoTipo.control,
        nombre: punto.nombre.trim(),
        latitud: punto.latitud,
        longitud: punto.longitud,
      ),
  ];
  final controlesVuelta = List<RutaPunto>.from(controlesIda).reversed.toList();
  final ida = [origenPunto, ...paradasIda, ...controlesIda, destinoPunto];
  final vuelta = [
    destinoPunto,
    ...controlesVuelta,
    ...paradasVuelta,
    origenPunto,
  ];
  final trazado = 'Ida: ${_describir(ida)} | Vuelta: ${_describir(vuelta)}';
  final nota = descripcion?.trim();

  return RutaPreview(
    nombreLinea: nombre,
    nombreRuta: nombreRuta == null || nombreRuta.trim().isEmpty
        ? '$nombre - Ruta ida/vuelta'
        : nombreRuta.trim(),
    origenNombre: origen,
    destinoNombre: destino,
    latitudOrigen: latitudOrigen,
    longitudOrigen: longitudOrigen,
    latitudDestino: latitudDestino,
    longitudDestino: longitudDestino,
    paradas: paradasOrdenadas,
    ida: List<RutaPunto>.unmodifiable(ida),
    vuelta: List<RutaPunto>.unmodifiable(vuelta),
    puntosControl: List<RutaPunto>.unmodifiable(controlesIda),
    descripcionTrazado: nota == null || nota.isEmpty
        ? trazado
        : '$nota | $trazado',
  );
}

String _describir(List<RutaPunto> puntos) =>
    puntos.map((p) => p.nombre).join(' → ');
