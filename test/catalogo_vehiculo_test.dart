import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/catalogo_vehiculo.dart';

void main() {
  test('tipoVehiculoDesdeFila normaliza nombre y estado', () {
    final tipo = tipoVehiculoDesdeFila({
      'id_tipo_vehiculo': '3',
      'nombre': '  Coaster  ',
      'activo': 1,
    });

    expect(tipo.id, 3);
    expect(tipo.nombre, 'Coaster');
    expect(tipo.activo, isTrue);
  });

  test('marcaVehiculoDesdeFila conserva la dependencia del tipo', () {
    final marca = marcaVehiculoDesdeFila({
      'id_marca_vehiculo': 8,
      'id_tipo_vehiculo': '2',
      'nombre': '  Toyota ',
      'activo': true,
    });

    expect(marca.id, 8);
    expect(marca.idTipo, 2);
    expect(marca.nombre, 'Toyota');
  });

  test('marcasActivasPorTipo excluye inactivas y otros tipos', () {
    final marcas = [
      const MarcaVehiculoCatalogo(
        id: 1,
        idTipo: 1,
        nombre: 'Toyota',
        activo: true,
      ),
      const MarcaVehiculoCatalogo(
        id: 2,
        idTipo: 2,
        nombre: 'Nissan',
        activo: true,
      ),
      const MarcaVehiculoCatalogo(
        id: 3,
        idTipo: 1,
        nombre: 'Mazda',
        activo: false,
      ),
    ];

    final visibles = marcasActivasPorTipo(marcas, 1);

    expect(visibles.map((marca) => marca.nombre), ['Toyota']);
  });

  test('modelosActivosPorTipoMarca aplica ambas dependencias', () {
    final modelos = [
      const ModeloVehiculoCatalogo(
        id: 1,
        idTipo: 1,
        idMarca: 10,
        nombre: 'Corolla',
        activo: true,
      ),
      const ModeloVehiculoCatalogo(
        id: 2,
        idTipo: 1,
        idMarca: 11,
        nombre: 'Sentra',
        activo: true,
      ),
      const ModeloVehiculoCatalogo(
        id: 3,
        idTipo: 2,
        idMarca: 10,
        nombre: 'Hiace',
        activo: true,
      ),
      const ModeloVehiculoCatalogo(
        id: 4,
        idTipo: 1,
        idMarca: 10,
        nombre: 'Inactivo',
        activo: false,
      ),
    ];

    final visibles = modelosActivosPorTipoMarca(modelos, 1, 10);

    expect(visibles.map((modelo) => modelo.nombre), ['Corolla']);
  });

  test('catalogoVehiculosDesdeRespuesta ignora filas sin identificador', () {
    final catalogo = catalogoVehiculosDesdeRespuesta(
      tipos: [
        {'id_tipo_vehiculo': 1, 'nombre': 'Trufi', 'activo': true},
        {'id_tipo_vehiculo': null, 'nombre': 'Sin id', 'activo': true},
      ],
      marcas: [
        {
          'id_marca_vehiculo': 5,
          'id_tipo_vehiculo': 1,
          'nombre': 'Toyota',
          'activo': true,
        },
      ],
      modelos: [
        {
          'id_modelo': 9,
          'id_tipo_vehiculo': 1,
          'id_marca_vehiculo': 5,
          'nombre': 'Corolla',
          'activo': true,
        },
      ],
    );

    expect(catalogo.tipos.map((tipo) => tipo.nombre), ['Trufi']);
    expect(catalogo.marcas, hasLength(1));
    expect(catalogo.modelos, hasLength(1));
  });
}
