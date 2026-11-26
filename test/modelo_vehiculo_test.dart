import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/modelo_vehiculo.dart';

void main() {
  test('modeloVehiculoDesdeFila normaliza tipos y estado', () {
    final modelo = modeloVehiculoDesdeFila({
      'id_modelo': '7',
      'nombre': '  Corolla  ',
      'marca': ' Toyota ',
      'activo': 1,
    });

    expect(modelo.id, 7);
    expect(modelo.nombre, 'Corolla');
    expect(modelo.marca, 'Toyota');
    expect(modelo.activo, isTrue);
  });

  test('validarNombreModelo exige al menos dos caracteres', () {
    expect(validarNombreModelo(''), isNotNull);
    expect(validarNombreModelo(' A '), isNotNull);
    expect(validarNombreModelo('Corolla'), isNull);
  });

  test('validarMarcaModelo exige al menos dos caracteres', () {
    expect(validarMarcaModelo(''), isNotNull);
    expect(validarMarcaModelo('T'), isNotNull);
    expect(validarMarcaModelo('Toyota'), isNull);
  });

  test('claveModeloVehiculo ignora mayusculas y espacios', () {
    expect(
      claveModeloVehiculo('  COROLLA ', ' toyota'),
      claveModeloVehiculo('Corolla', 'Toyota'),
    );
  });

  test('mensajeErrorModeloVehiculo traduce conflicto de duplicado', () {
    expect(
      mensajeErrorModeloVehiculo(
        Exception(
          'duplicate key value violates unique constraint '
          '"modelo_vehiculo_nombre_marca_uniq" (23505)',
        ),
      ),
      'Ya existe un modelo con el mismo nombre y marca.',
    );
    expect(
      mensajeErrorModeloVehiculo(Exception('network down')),
      'Error al guardar el modelo. Intente de nuevo.',
    );
  });
}
