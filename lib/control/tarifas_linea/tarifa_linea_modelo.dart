import 'package:trufi/control/tarifas_linea/tarifa_distancia_modelo.dart';

class TarifaGlobal {
  final int id;
  final String tipo;
  final double monto;
  final String descripcion;
  final bool activo;
  final String updatedAt;
  final ConfigTarifaDistancia distancia;

  const TarifaGlobal({
    required this.id,
    required this.tipo,
    required this.monto,
    required this.descripcion,
    required this.activo,
    this.updatedAt = '',
    this.distancia = ConfigTarifaDistancia.desactivada,
  });

  factory TarifaGlobal.fromRow(Map<String, dynamic> row) {
    return TarifaGlobal(
      id: _entero(row['id_tarifa'] ?? row['id']) ?? 0,
      tipo: _texto(row['tipo']),
      monto: _decimal(row['monto']) ?? 0,
      descripcion: _texto(row['descripcion']),
      activo: _booleano(row['activo']),
      updatedAt: _texto(row['updated_at'] ?? row['updatedAt']),
      distancia: ConfigTarifaDistancia.fromRow(row),
    );
  }
}

class LineaTarifa {
  final int id;
  final String nombre;
  final String descripcion;
  final String origenNombre;
  final String destinoNombre;
  final double? latitudOrigen;
  final double? longitudOrigen;
  final double? latitudDestino;
  final double? longitudDestino;

  const LineaTarifa({
    required this.id,
    required this.nombre,
    this.descripcion = '',
    this.origenNombre = '',
    this.destinoNombre = '',
    this.latitudOrigen,
    this.longitudOrigen,
    this.latitudDestino,
    this.longitudDestino,
  });

  bool get tieneOrigenDestino =>
      esCoordenadaValida(latitudOrigen, longitudOrigen) &&
      esCoordenadaValida(latitudDestino, longitudDestino);

  factory LineaTarifa.fromRow(Map<String, dynamic> row) {
    return LineaTarifa(
      id: _entero(row['id_linea'] ?? row['id']) ?? 0,
      nombre: _texto(row['nombre_linea'] ?? row['nombre']),
      descripcion: _texto(row['descripcion']),
      origenNombre: _texto(row['origen_nombre']),
      destinoNombre: _texto(row['destino_nombre']),
      latitudOrigen: _decimal(row['latitud_origen']),
      longitudOrigen: _decimal(row['longitud_origen']),
      latitudDestino: _decimal(row['latitud_destino']),
      longitudDestino: _decimal(row['longitud_destino']),
    );
  }
}

class TarifaLineaOverride {
  final int idLinea;
  final String tipo;
  final double monto;
  final String descripcion;
  final String updatedAt;

  const TarifaLineaOverride({
    required this.idLinea,
    required this.tipo,
    required this.monto,
    this.descripcion = '',
    this.updatedAt = '',
  });

  factory TarifaLineaOverride.fromRow(Map<String, dynamic> row) {
    return TarifaLineaOverride(
      idLinea: _entero(row['id_linea']) ?? 0,
      tipo: _texto(row['tipo']),
      monto: _decimal(row['monto']) ?? 0,
      descripcion: _texto(row['descripcion']),
      updatedAt: _texto(row['updated_at'] ?? row['updatedAt']),
    );
  }
}

class TarifaEfectivaPorLinea {
  final int idLinea;
  final String tipo;
  final double montoGlobal;
  final double monto;
  final String descripcionGlobal;
  final String descripcion;
  final bool personalizada;
  final String updatedAt;

  const TarifaEfectivaPorLinea({
    required this.idLinea,
    required this.tipo,
    required this.montoGlobal,
    required this.monto,
    required this.descripcionGlobal,
    required this.descripcion,
    required this.personalizada,
    this.updatedAt = '',
  });
}

class LineaConCambios {
  final LineaTarifa linea;
  final List<TarifaEfectivaPorLinea> cambios;

  const LineaConCambios({required this.linea, required this.cambios});
}

class TarifaLineaCambio {
  final String tipo;
  final double monto;

  const TarifaLineaCambio({required this.tipo, required this.monto});
}

class TarifaLineaFormResultado {
  final int idLinea;
  final List<TarifaLineaCambio> cambios;
  final List<String> tiposRestablecer;
  final ConfigTarifaDistanciaLinea? distancia;

  const TarifaLineaFormResultado({
    required this.idLinea,
    required this.cambios,
    required this.tiposRestablecer,
    this.distancia,
  });
}

List<TarifaEfectivaPorLinea> combinarTarifasPorLinea({
  required List<TarifaGlobal> globales,
  required List<TarifaLineaOverride> overrides,
  required int idLinea,
}) {
  final porTipo = <String, TarifaLineaOverride>{};
  for (final override in overrides) {
    if (override.idLinea == idLinea) {
      porTipo[_normalizar(override.tipo)] = override;
    }
  }

  return globales.map((global) {
    final override = porTipo[_normalizar(global.tipo)];
    final distinto =
        override != null && (override.monto - global.monto).abs() > 0.001;
    return TarifaEfectivaPorLinea(
      idLinea: idLinea,
      tipo: global.tipo,
      montoGlobal: global.monto,
      monto: override?.monto ?? global.monto,
      descripcionGlobal: global.descripcion,
      descripcion: override == null || override.descripcion.trim().isEmpty
          ? global.descripcion
          : override.descripcion,
      personalizada: distinto,
      updatedAt: override?.updatedAt ?? '',
    );
  }).toList();
}

List<LineaConCambios> lineasConTarifasDiferentes({
  required List<TarifaGlobal> globales,
  required List<TarifaLineaOverride> overrides,
  required List<LineaTarifa> lineas,
}) {
  final resultados = <LineaConCambios>[];
  for (final linea in lineas) {
    final cambios = combinarTarifasPorLinea(
      globales: globales,
      overrides: overrides,
      idLinea: linea.id,
    ).where((tarifa) => tarifa.personalizada).toList();
    if (cambios.isNotEmpty) {
      resultados.add(LineaConCambios(linea: linea, cambios: cambios));
    }
  }
  return resultados;
}

String? validarTipoTarifa(String? valor) {
  final texto = valor?.trim() ?? '';
  if (texto.isEmpty) return 'Escribe el tipo de tarifa';
  if (texto.length > 40) return 'El tipo no puede superar 40 caracteres';
  return null;
}

String? validarDescripcionTarifa(String? valor) {
  final texto = valor?.trim() ?? '';
  if (texto.length > 200) {
    return 'La descripción no puede superar 200 caracteres';
  }
  return null;
}

double? parseMontoTarifa(String? valor) {
  final texto = _numeroTexto(valor);
  if (texto.isEmpty) return null;
  return double.tryParse(texto);
}

double? parseMontoTarifaLinea(String? valor) => parseMontoTarifa(valor);

String? validarMontoTarifa(String? valor) {
  final texto = valor?.trim() ?? '';
  if (texto.isEmpty) return 'Escribe el monto';
  final monto = parseMontoTarifa(texto);
  if (monto == null) return 'El monto debe ser un número válido';
  if (monto < 0) return 'El monto no puede ser negativo';
  final normalizado = _numeroTexto(texto);
  final parteDecimal = normalizado.split('.').last;
  if (normalizado.contains('.') && parteDecimal.length > 2) {
    return 'El monto debe tener máximo 2 decimales';
  }
  return null;
}

String? validarMontoTarifaLinea(String? valor) => validarMontoTarifa(valor);

String _normalizar(String valor) => valor.trim().toLowerCase();

String _texto(dynamic valor) => valor == null ? '' : valor.toString();

int? _entero(dynamic valor) {
  if (valor is int) return valor;
  if (valor is num) return valor.toInt();
  return int.tryParse(_texto(valor));
}

double? _decimal(dynamic valor) {
  if (valor is num) return valor.toDouble();
  return parseMontoTarifa(_texto(valor));
}

bool _booleano(dynamic valor) {
  if (valor is bool) return valor;
  if (valor is num) return valor == 1;
  return _texto(valor).toLowerCase() == 'true';
}

String _numeroTexto(String? valor) => (valor ?? '').trim().replaceAll(',', '.');
