class TipoVehiculoCatalogo {
  const TipoVehiculoCatalogo({
    required this.id,
    required this.nombre,
    required this.activo,
  });

  final int id;
  final String nombre;
  final bool activo;
}

class MarcaVehiculoCatalogo {
  const MarcaVehiculoCatalogo({
    required this.id,
    required this.idTipo,
    required this.nombre,
    required this.activo,
  });

  final int id;
  final int idTipo;
  final String nombre;
  final bool activo;
}

class ModeloVehiculoCatalogo {
  const ModeloVehiculoCatalogo({
    required this.id,
    required this.idTipo,
    required this.idMarca,
    required this.nombre,
    required this.activo,
  });

  final int id;
  final int idTipo;
  final int idMarca;
  final String nombre;
  final bool activo;
}

class CatalogoVehiculos {
  const CatalogoVehiculos({
    required this.tipos,
    required this.marcas,
    required this.modelos,
  });

  final List<TipoVehiculoCatalogo> tipos;
  final List<MarcaVehiculoCatalogo> marcas;
  final List<ModeloVehiculoCatalogo> modelos;
}

int? _entero(Object? valor) {
  if (valor is int) return valor;
  if (valor is num) return valor.toInt();
  if (valor is String) return int.tryParse(valor.trim());
  return null;
}

bool _activo(Object? valor) =>
    valor == true || valor == 1 || valor == '1' || valor == 't';

String _texto(Object? valor) => valor?.toString().trim() ?? '';

TipoVehiculoCatalogo tipoVehiculoDesdeFila(Map<String, dynamic> fila) {
  return TipoVehiculoCatalogo(
    id: _entero(fila['id_tipo_vehiculo']) ?? 0,
    nombre: _texto(fila['nombre']),
    activo: _activo(fila['activo']),
  );
}

MarcaVehiculoCatalogo marcaVehiculoDesdeFila(Map<String, dynamic> fila) {
  return MarcaVehiculoCatalogo(
    id: _entero(fila['id_marca_vehiculo']) ?? 0,
    idTipo: _entero(fila['id_tipo_vehiculo']) ?? 0,
    nombre: _texto(fila['nombre']),
    activo: _activo(fila['activo']),
  );
}

ModeloVehiculoCatalogo modeloVehiculoDesdeFila(Map<String, dynamic> fila) {
  return ModeloVehiculoCatalogo(
    id: _entero(fila['id_modelo']) ?? 0,
    idTipo: _entero(fila['id_tipo_vehiculo']) ?? 0,
    idMarca: _entero(fila['id_marca_vehiculo']) ?? 0,
    nombre: _texto(fila['nombre']),
    activo: _activo(fila['activo']),
  );
}

List<TipoVehiculoCatalogo> tiposActivos(
  List<TipoVehiculoCatalogo> tipos,
) => tipos.where((tipo) => tipo.activo).toList();

List<MarcaVehiculoCatalogo> marcasActivasPorTipo(
  List<MarcaVehiculoCatalogo> marcas,
  int? idTipo,
) => marcas.where((marca) => marca.activo && marca.idTipo == idTipo).toList();

List<ModeloVehiculoCatalogo> modelosActivosPorTipoMarca(
  List<ModeloVehiculoCatalogo> modelos,
  int? idTipo,
  int? idMarca,
) => modelos
    .where(
      (modelo) =>
          modelo.activo && modelo.idTipo == idTipo && modelo.idMarca == idMarca,
    )
    .toList();

CatalogoVehiculos catalogoVehiculosDesdeRespuesta({
  required List<dynamic> tipos,
  required List<dynamic> marcas,
  required List<dynamic> modelos,
}) {
  List<Map<String, dynamic>> filas(List<dynamic> valores) => valores
      .whereType<Map>()
      .map((fila) => Map<String, dynamic>.from(fila))
      .toList();

  final tiposValidos = filas(tipos)
      .map(tipoVehiculoDesdeFila)
      .where((tipo) => tipo.id > 0)
      .toList();
  final marcasValidas = filas(marcas)
      .map(marcaVehiculoDesdeFila)
      .where((marca) => marca.id > 0 && marca.idTipo > 0)
      .toList();
  final modelosValidos = filas(modelos)
      .map(modeloVehiculoDesdeFila)
      .where(
        (modelo) =>
            modelo.id > 0 && modelo.idTipo > 0 && modelo.idMarca > 0,
      )
      .toList();

  return CatalogoVehiculos(
    tipos: List<TipoVehiculoCatalogo>.unmodifiable(tiposValidos),
    marcas: List<MarcaVehiculoCatalogo>.unmodifiable(marcasValidas),
    modelos: List<ModeloVehiculoCatalogo>.unmodifiable(modelosValidos),
  );
}
