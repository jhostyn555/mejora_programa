import 'package:supabase_flutter/supabase_flutter.dart';

import 'catalogo_vehiculo.dart';

class DatosChoferCargados {
  const DatosChoferCargados({
    required this.licencia,
    required this.placa,
    required this.tipo,
    required this.descripcion,
    required this.asientos,
    required this.asientosOcupados,
    required this.idLinea,
    required this.lineas,
    this.catalogo = const CatalogoVehiculos(tipos: [], marcas: [], modelos: []),
    this.idTipoCatalogo,
    this.idMarcaCatalogo,
    this.idModeloCatalogo,
  });

  final String licencia;
  final String placa;
  final String? tipo;
  final String descripcion;
  final String asientos;
  final int asientosOcupados;
  final int? idLinea;
  final List<Map<String, dynamic>> lineas;
  final CatalogoVehiculos catalogo;
  final int? idTipoCatalogo;
  final int? idMarcaCatalogo;
  final int? idModeloCatalogo;

  DatosChoferCargados copyWith({
    String? licencia,
    String? placa,
    String? tipo,
    String? descripcion,
    String? asientos,
    int? asientosOcupados,
    int? idLinea,
    List<Map<String, dynamic>>? lineas,
    CatalogoVehiculos? catalogo,
    int? idTipoCatalogo,
    int? idMarcaCatalogo,
    int? idModeloCatalogo,
  }) {
    return DatosChoferCargados(
      licencia: licencia ?? this.licencia,
      placa: placa ?? this.placa,
      tipo: tipo ?? this.tipo,
      descripcion: descripcion ?? this.descripcion,
      asientos: asientos ?? this.asientos,
      asientosOcupados: asientosOcupados ?? this.asientosOcupados,
      idLinea: idLinea ?? this.idLinea,
      lineas: lineas ?? this.lineas,
      catalogo: catalogo ?? this.catalogo,
      idTipoCatalogo: idTipoCatalogo ?? this.idTipoCatalogo,
      idMarcaCatalogo: idMarcaCatalogo ?? this.idMarcaCatalogo,
      idModeloCatalogo: idModeloCatalogo ?? this.idModeloCatalogo,
    );
  }
}

class DatosChoferFormulario {
  const DatosChoferFormulario({
    required this.licencia,
    required this.placa,
    required this.tipo,
    required this.descripcion,
    required this.asientos,
    required this.idLinea,
    this.idTipo,
    this.idMarca,
    this.idModelo,
  });

  final String licencia;
  final String placa;
  final String tipo;
  final String descripcion;
  final int asientos;
  final int idLinea;
  final int? idTipo;
  final int? idMarca;
  final int? idModelo;
}

typedef CargarDatosChoferAdmin = Future<DatosChoferCargados> Function();
typedef GuardarDatosChoferAdmin =
    Future<void> Function(DatosChoferFormulario datos);

int? _idEntero(Object? valor) {
  if (valor is int) return valor;
  if (valor is num) return valor.toInt();
  if (valor is String) return int.tryParse(valor.trim());
  return null;
}

String? _texto(Object? valor) => valor?.toString();

bool esLicenciaPlaceholder(String? valor) =>
    valor != null && valor.trim().toUpperCase().startsWith('AUTO-');

bool esPlacaPlaceholder(String? valor) =>
    valor != null && valor.trim().toUpperCase().startsWith('PEND-');

String licenciaInicial(String? valor) =>
    esLicenciaPlaceholder(valor) ? '' : valor?.trim() ?? '';

String placaInicial(String? valor) =>
    esPlacaPlaceholder(valor) ? '' : valor?.trim().toUpperCase() ?? '';

String? validarLicenciaAdmin(String? valor) {
  final licencia = valor?.trim() ?? '';
  if (licencia.isEmpty || esLicenciaPlaceholder(licencia)) {
    return 'Escribe la licencia real';
  }
  if (licencia.length > 50) {
    return 'La licencia debe tener máximo 50 caracteres';
  }
  return null;
}

String? validarPlacaAdmin(String? valor) {
  final placa = valor?.trim() ?? '';
  if (placa.isEmpty) return 'Escribe la placa';
  if (esPlacaPlaceholder(placa)) return 'Escribe la placa real';
  if (placa.length > 20) return 'La placa debe tener máximo 20 caracteres';
  return null;
}

String? validarTipoAdmin(String? valor) =>
    valor == null ? 'Selecciona el tipo de vehículo' : null;

String? validarDescripcionAdmin(String? valor) {
  final descripcion = valor?.trim() ?? '';
  if (descripcion.isEmpty) return 'Describe el vehículo';
  if (descripcion.length > 500) {
    return 'La descripción debe tener máximo 500 caracteres';
  }
  return null;
}

String? validarAsientosAdmin(String? valor, {int ocupados = 0}) {
  final asientos = int.tryParse(valor?.trim() ?? '');
  if (asientos == null || asientos < 1 || asientos > 100) {
    return 'Ingresa entre 1 y 100 asientos';
  }
  if (asientos < ocupados) {
    return 'Hay más pasajeros que la capacidad indicada';
  }
  return null;
}

DatosChoferCargados datosChoferDesdeRespuesta({
  required Map<String, dynamic> chofer,
  required List<dynamic> vehiculos,
  required List<dynamic> lineas,
  CatalogoVehiculos? catalogo,
}) {
  final filasVehiculos = vehiculos
      .whereType<Map>()
      .map((fila) => Map<String, dynamic>.from(fila))
      .toList();
  filasVehiculos.sort((a, b) {
    final activoA = a['activo'] == true ? 0 : 1;
    final activoB = b['activo'] == true ? 0 : 1;
    final porActivo = activoA.compareTo(activoB);
    if (porActivo != 0) return porActivo;
    return (_idEntero(b['id_vehiculo']) ?? 0).compareTo(
      _idEntero(a['id_vehiculo']) ?? 0,
    );
  });

  final filasLineas = lineas
      .whereType<Map>()
      .map((fila) => Map<String, dynamic>.from(fila))
      .toList();
  final idsLineas = filasLineas
      .map((fila) => _idEntero(fila['id_linea']))
      .whereType<int>()
      .toSet();
  final vehiculo = filasVehiculos.isEmpty ? null : filasVehiculos.first;
  final idLineaVehiculo = _idEntero(vehiculo?['id_linea']);
  final idLinea = idLineaVehiculo != null && idsLineas.contains(idLineaVehiculo)
      ? idLineaVehiculo
      : null;

  return DatosChoferCargados(
    licencia: licenciaInicial(_texto(chofer['licencia'])),
    placa: placaInicial(_texto(vehiculo?['placa'])),
    tipo: _texto(vehiculo?['tipo_vehiculo']),
    descripcion: _texto(vehiculo?['descripcion'])?.trim() ?? '',
    asientos: _texto(vehiculo?['asientos_totales'])?.trim() ?? '',
    asientosOcupados: _idEntero(vehiculo?['asientos_ocupados']) ?? 0,
    idLinea: idLinea,
    lineas: filasLineas,
    catalogo:
        catalogo ?? const CatalogoVehiculos(tipos: [], marcas: [], modelos: []),
    idTipoCatalogo: _idEntero(vehiculo?['id_tipo_vehiculo']),
    idMarcaCatalogo: _idEntero(vehiculo?['id_marca_vehiculo']),
    idModeloCatalogo: _idEntero(vehiculo?['id_modelo_vehiculo']),
  );
}

Map<String, dynamic> paramsAdminSaveDriverVehicle({
  required String target,
  required String license,
  required String plate,
  required String type,
  required String description,
  required int seats,
  required int lineId,
  int? idTipo,
  int? idMarca,
  int? idModelo,
}) {
  return {
    'target': target,
    'p_license': license.trim(),
    'p_plate': plate.trim().toUpperCase(),
    'p_type': type,
    'p_description': description.trim(),
    'p_seats': seats,
    'p_line': lineId,
    'p_id_tipo': ?idTipo,
    'p_id_marca': ?idMarca,
    'p_id_modelo': ?idModelo,
  };
}

const Map<String, String> _mensajesErrorChoferPermitidos = {
  'Escribe la licencia real (máximo 50 caracteres)':
      'Escribe una licencia válida (máximo 50 caracteres).',
  'Escribe una placa válida (máximo 20 caracteres)':
      'Escribe una placa válida (máximo 20 caracteres).',
  'Selecciona Trufi, Micro o Coaster': 'Selecciona Trufi, Micro o Coaster.',
  'Describe el vehículo (máximo 500 caracteres)':
      'Describe el vehículo (máximo 500 caracteres).',
  'La capacidad debe estar entre 1 y 100 asientos':
      'La capacidad debe estar entre 1 y 100 asientos.',
  'La capacidad no puede ser menor que los asientos ocupados':
      'La capacidad no puede ser menor que los asientos ocupados.',
  'Selecciona una línea activa': 'Selecciona una línea activa.',
  'El usuario seleccionado no es chofer':
      'El usuario seleccionado no es chofer.',
  'El usuario no tiene persona asociada':
      'El usuario no tiene datos de chofer completos.',
  'El usuario aún no tiene registro de chofer':
      'El usuario aún no tiene registro de chofer.',
  'El usuario aún no tiene registro de chofer.':
      'El usuario aún no tiene registro de chofer.',
  'El chofer no tiene vehículo activo': 'El chofer no tiene vehículo activo.',
  'Solo un administrador puede editar datos de chofer':
      'No tienes permisos para editar estos datos.',
  'Un administrador no puede editar sus propios datos de chofer':
      'No puedes editar tus propios datos desde aquí.',
  'Usuario no encontrado': 'No se encontró el usuario seleccionado.',
  'No se encontró la persona asociada al usuario.':
      'El usuario no tiene datos de chofer completos.',
};

String mensajeErrorEditarChofer(Object error) {
  if (error is PostgrestException && error.code == '23505') {
    return 'Esa placa o licencia ya está registrada. Revisa los datos.';
  }
  final mensaje = switch (error) {
    PostgrestException() => error.message,
    StateError() => error.message.replaceFirst('Bad state: ', ''),
    _ => '',
  };
  return _mensajesErrorChoferPermitidos[mensaje] ??
      'No se pudo completar la operación. Revisa tu conexión e inténtalo otra vez.';
}
