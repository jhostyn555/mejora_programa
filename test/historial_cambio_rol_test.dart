import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/historial_cambio_rol.dart';

void main() {
  group('CambioRolHistorial.fromRow', () {
    test('normaliza roles, fecha, nombres y detalle', () {
      final cambio = CambioRolHistorial.fromRow(
        {
          'id_historial': 7,
          'id_usuario': 'u-1',
          'actor': 'admin-1',
          'rol_anterior': 'chofer',
          'rol_nuevo': 'cliente',
          'fecha_hora': '2026-11-25T10:30:00Z',
          'detalle':
              'Rol anterior: chofer; rol nuevo: cliente. licencia AUTO-1',
          'motivo': 'cambio de rol',
        },
        nombres: const {'u-1': 'Ana Pérez', 'admin-1': 'Carla Ruiz'},
      );

      expect(cambio.id, 7);
      expect(cambio.rolAnteriorEtiqueta, 'Chofer');
      expect(cambio.rolNuevoEtiqueta, 'Cliente');
      expect(cambio.usuarioTexto, 'Ana Pérez');
      expect(cambio.actorTexto, 'Carla Ruiz');
      expect(cambio.detalle, contains('AUTO-1'));
      expect(cambio.fechaTexto, '25/11/2026');
    });

    test('usa marcadores cuando no hay nombres ni fecha', () {
      final cambio = CambioRolHistorial.fromRow({
        'id_historial': 8,
        'id_usuario': 'u-2',
        'actor': null,
        'rol_anterior': 'control',
        'rol_nuevo': 'transportista',
        'detalle': 'cambio',
      });

      expect(cambio.rolAnteriorEtiqueta, 'Control');
      expect(cambio.rolNuevoEtiqueta, 'Transportista');
      expect(cambio.usuarioTexto, 'Usuario u-2');
      expect(cambio.actorTexto, 'Sistema');
      expect(cambio.fechaTexto, 'N/A');
    });

    test('admin y cliente tienen etiquetas legibles', () {
      final cambio = CambioRolHistorial.fromRow({
        'id_historial': 9,
        'id_usuario': 'u-3',
        'rol_anterior': 'admin',
        'rol_nuevo': 'cliente',
        'detalle': 'cambio',
      });

      expect(cambio.rolAnteriorEtiqueta, 'Administrador');
      expect(cambio.rolNuevoEtiqueta, 'Cliente');
    });
  });

  group('helpers de historial de viajes', () {
    test('usa snapshots cuando el chofer o vehículo ya no existen', () {
      final fila = <String, dynamic>{
        'transportista': 'Sin asignar',
        'placa': 'N/A',
        'id_chofer_snapshot': 41,
        'placa_snapshot': 'TEST-123',
        'nombre_chofer_snapshot': 'Ana Pérez',
        'descripcion_cambio': 'Rol anterior: chofer; rol nuevo: cliente.',
      };

      expect(transportistaDeHistorial(fila), 'Ana Pérez');
      expect(placaDeHistorial(fila), 'TEST-123');
      expect(descripcionCambioDeHistorial(fila), contains('chofer'));
    });

    test('conserva valores actuales cuando no hay cambio de rol', () {
      final fila = <String, dynamic>{
        'transportista': 'Luis Chofer',
        'placa': 'ABC-123',
        'id_chofer_snapshot': null,
        'placa_snapshot': null,
        'descripcion_cambio': null,
      };

      expect(transportistaDeHistorial(fila), 'Luis Chofer');
      expect(placaDeHistorial(fila), 'ABC-123');
      expect(descripcionCambioDeHistorial(fila), isEmpty);
    });

    test(
      'muestra id de chofer cuando solo se conservó el snapshot numérico',
      () {
        final fila = <String, dynamic>{'id_chofer_snapshot': 77};

        expect(transportistaDeHistorial(fila), 'Chofer #77');
      },
    );

    test('usa la línea del snapshot cuando el vehículo ya no existe', () {
      expect(
        lineaDeHistorial({'linea_nombre': 'N/A', 'id_linea_snapshot': 12}),
        'Línea 12',
      );
      expect(
        lineaDeHistorial({
          'linea_nombre': 'MiniBus 270',
          'id_linea_snapshot': 12,
        }),
        'MiniBus 270',
      );
    });
  });
}
