import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/catalogo_vehiculo.dart';
import 'package:trufi/admin/editar_chofer_datos.dart';

void main() {
  test('paramsAdminSaveDriverVehicle envia los ids del catalogo', () {
    final params = paramsAdminSaveDriverVehicle(
      target: 'user-1',
      license: ' LIC-1 ',
      plate: ' trufi-1 ',
      type: 'Trufi',
      description: '  Rojo  ',
      seats: 20,
      lineId: 7,
      idTipo: 1,
      idMarca: 2,
      idModelo: 3,
    );

    expect(params['p_id_tipo'], 1);
    expect(params['p_id_marca'], 2);
    expect(params['p_id_modelo'], 3);
    expect(params['p_plate'], 'TRUFI-1');
  });

  test('paramsAdminSaveDriverVehicle no envia claves nulas del catalogo', () {
    final params = paramsAdminSaveDriverVehicle(
      target: 'user-1',
      license: 'LIC-1',
      plate: 'TRUFI-1',
      type: 'Trufi',
      description: 'Rojo',
      seats: 20,
      lineId: 7,
    );

    expect(params.containsKey('p_id_tipo'), isFalse);
    expect(params.containsKey('p_id_marca'), isFalse);
    expect(params.containsKey('p_id_modelo'), isFalse);
  });

  test('DatosChoferFormulario conserva los ids del catalogo', () {
    const datos = DatosChoferFormulario(
      licencia: 'LIC-1',
      placa: 'TRUFI-1',
      tipo: 'Trufi',
      descripcion: 'Rojo',
      asientos: 20,
      idLinea: 7,
      idTipo: 1,
      idMarca: 2,
      idModelo: 3,
    );

    expect(datos.idTipo, 1);
    expect(datos.idMarca, 2);
    expect(datos.idModelo, 3);
  });

  test('datosChoferDesdeRespuesta conserva el catalogo cargado', () {
    final catalogo = CatalogoVehiculos(
      tipos: const [
        TipoVehiculoCatalogo(id: 1, nombre: 'Trufi', activo: true),
      ],
      marcas: const [],
      modelos: const [],
    );

    final datos = datosChoferDesdeRespuesta(
      chofer: {'licencia': 'LIC-1'},
      vehiculos: [
        {
          'id_vehiculo': 1,
          'placa': 'TRUFI-1',
          'id_tipo_vehiculo': 1,
          'tipo_vehiculo': 'Trufi',
        },
      ],
      lineas: [],
      catalogo: catalogo,
    );

    expect(datos.idTipoCatalogo, 1);
    expect(datos.catalogo.tipos, hasLength(1));
  });
}
