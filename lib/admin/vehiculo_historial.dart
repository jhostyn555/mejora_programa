class ViajeHistorialVehiculo {
  const ViajeHistorialVehiculo({
    required this.inicio,
    required this.fin,
    required this.observacion,
    required this.pasajeros,
  });

  final String inicio;
  final String fin;
  final String observacion;
  final int? pasajeros;
}

class VehiculoRegistroHistorial {
  const VehiculoRegistroHistorial({
    required this.id,
    this.idVehiculo,
    required this.placa,
    required this.tipo,
    required this.marca,
    required this.modelo,
    required this.fecha,
    required this.chofer,
  });

  final int? id;
  final int? idVehiculo;
  final String placa;
  final String tipo;
  final String marca;
  final String modelo;
  final String fecha;
  final String chofer;
}

int? _entero(Object? valor) {
  if (valor is int) return valor;
  if (valor is num) return valor.toInt();
  if (valor is String) return int.tryParse(valor.trim());
  return null;
}

String _texto(Object? valor, {String vacio = '—'}) {
  final texto = valor?.toString().trim() ?? '';
  return texto.isEmpty ? vacio : texto;
}

String fechaHistorialLegible(Object? valor) {
  if (valor is! String) return '—';
  final fecha = DateTime.tryParse(valor);
  if (fecha == null) return '—';
  final utc = fecha.toUtc();
  final dia = utc.day.toString().padLeft(2, '0');
  final mes = utc.month.toString().padLeft(2, '0');
  final hora = utc.hour.toString().padLeft(2, '0');
  final minuto = utc.minute.toString().padLeft(2, '0');
  return '${utc.year}-$mes-$dia $hora:$minuto';
}

VehiculoRegistroHistorial vehiculoHistorialDesdeFila(
  Map<String, dynamic> fila,
) {
  return VehiculoRegistroHistorial(
    id: _entero(fila['id_historial']),
    idVehiculo: _entero(fila['id_vehiculo']),
    placa: _texto(fila['placa'], vacio: 'Sin placa'),
    tipo: _texto(fila['tipo_nombre'] ?? fila['tipo_vehiculo']),
    marca: _texto(fila['marca_nombre'] ?? fila['marca']),
    modelo: _texto(fila['modelo_nombre'] ?? fila['modelo']),
    fecha: fechaHistorialLegible(fila['fecha'] ?? fila['created_at']),
    chofer: _texto(fila['chofer_nombre'] ?? fila['chofer']),
  );
}

List<VehiculoRegistroHistorial> vehiculosHistorialDesdeFilas(
  List<dynamic> filas,
) => filas
    .whereType<Map>()
    .map((fila) => vehiculoHistorialDesdeFila(Map<String, dynamic>.from(fila)))
    .toList();

Map<int, String> _nombresCatalogo(List<dynamic> filas, String claveId) {
  final nombres = <int, String>{};
  for (final fila in filas.whereType<Map>()) {
    final mapa = Map<String, dynamic>.from(fila);
    final id = _entero(mapa[claveId]);
    final nombre = _texto(mapa['nombre'], vacio: '');
    if (id != null && nombre.isNotEmpty) nombres[id] = nombre;
  }
  return nombres;
}

List<VehiculoRegistroHistorial> vehiculosHistorialDesdeVehiculos({
  required Set<int> idsVehiculos,
  required List<dynamic> vehiculos,
  required List<dynamic> personas,
  required List<dynamic> choferes,
  required List<dynamic> tipos,
  required List<dynamic> marcas,
  required List<dynamic> modelos,
}) {
  final nombrePersonaPorId = _nombresCatalogo(personas, 'id_persona');
  final tiposPorId = _nombresCatalogo(tipos, 'id_tipo_vehiculo');
  final marcasPorId = _nombresCatalogo(marcas, 'id_marca_vehiculo');
  final modelosPorId = _nombresCatalogo(modelos, 'id_modelo');

  final personaPorChofer = <int, int>{};
  for (final fila in choferes.whereType<Map>()) {
    final chofer = Map<String, dynamic>.from(fila);
    final idChofer = _entero(chofer['id_chofer']);
    final idPersona = _entero(chofer['id_persona']);
    if (idChofer != null && idPersona != null) {
      personaPorChofer[idChofer] = idPersona;
    }
  }

  final registros = <VehiculoRegistroHistorial>[];
  final emitidos = <int>{};
  for (final fila in vehiculos.whereType<Map>()) {
    final vehiculo = Map<String, dynamic>.from(fila);
    final idVehiculo = _entero(vehiculo['id_vehiculo']);
    if (idVehiculo == null ||
        !idsVehiculos.contains(idVehiculo) ||
        !emitidos.add(idVehiculo)) {
      continue;
    }

    final idChofer = _entero(vehiculo['id_chofer']);
    final idPersona = idChofer == null ? null : personaPorChofer[idChofer];
    final nombreChofer = idPersona == null
        ? '—'
        : nombrePersonaPorId[idPersona] ?? '—';

    registros.add(
      VehiculoRegistroHistorial(
        id: idVehiculo,
        idVehiculo: idVehiculo,
        placa: _texto(vehiculo['placa'], vacio: 'Sin placa'),
        tipo:
            tiposPorId[_entero(vehiculo['id_tipo_vehiculo'])] ??
            _texto(vehiculo['tipo_vehiculo']),
        marca: marcasPorId[_entero(vehiculo['id_marca_vehiculo'])] ?? '—',
        modelo: modelosPorId[_entero(vehiculo['id_modelo_vehiculo'])] ?? '—',
        fecha: fechaHistorialLegible(
          vehiculo['created_at'] ?? vehiculo['updated_at'],
        ),
        chofer: _texto(nombreChofer),
      ),
    );
  }

  registros.sort((a, b) => b.fecha.compareTo(a.fecha));
  return registros;
}

ViajeHistorialVehiculo viajeHistorialDesdeFila(Map<String, dynamic> fila) {
  return ViajeHistorialVehiculo(
    inicio: fechaHistorialLegible(fila['fecha_inicio']),
    fin: fechaHistorialLegible(fila['fecha_fin']),
    observacion: _texto(
      fila['observacion_tiempo'],
      vacio: 'Sin observación del chofer',
    ),
    pasajeros: _entero(fila['cantidad_pasajeros']),
  );
}

List<ViajeHistorialVehiculo> viajesHistorialDesdeFilas(List<dynamic> filas) =>
    filas
        .whereType<Map>()
        .map((fila) => viajeHistorialDesdeFila(Map<String, dynamic>.from(fila)))
        .toList();
