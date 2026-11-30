import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:trufi/control/resumen_mapa_ruta.dart';
import 'package:trufi_core_maps/trufi_core_maps.dart';
import 'package:trufi_core_utils/trufi_core_utils.dart';

import 'punto_control.dart';
import 'ruta_mapa_datos.dart';
import 'ruta_picker_mapa.dart';
import 'ruta_preview.dart';

/// Par de botones reutilizable para obtener coordenadas de una ubicación.
///
/// Se usa para origen, destino, puntos de control y paradas. Cada botón
/// escribe latitud y longitud en los controladores indicados.
class UbicacionAcciones extends StatelessWidget {
  final String etiqueta;
  final TextEditingController latCtrl;
  final TextEditingController lngCtrl;
  final RutaPreview? preview;

  const UbicacionAcciones({
    super.key,
    required this.etiqueta,
    required this.latCtrl,
    required this.lngCtrl,
    this.preview,
  });

  void _aplicar(double latitud, double longitud) {
    latCtrl.text = latitud.toStringAsFixed(6);
    lngCtrl.text = longitud.toStringAsFixed(6);
  }

  Future<void> _usarUbicacionActual(BuildContext context) async {
    final service = LocationService();
    try {
      var status = await service.checkPermission();
      if (status != LocationPermissionStatus.granted) {
        status = await service.requestPermission();
      }
      if (status != LocationPermissionStatus.granted) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'No se pudo obtener la ubicación: permiso no concedido',
              ),
            ),
          );
        }
        return;
      }
      final location = await service.getCurrentLocation();
      if (location == null) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No se pudo obtener la ubicación actual'),
            ),
          );
        }
        return;
      }
      _aplicar(location.latitude, location.longitude);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo obtener la ubicación: $e')),
        );
      }
    } finally {
      service.dispose();
    }
  }

  Future<void> _elegirEnMapa(BuildContext context) async {
    final lat = parseCoordenada(latCtrl.text);
    final lng = parseCoordenada(lngCtrl.text);
    final inicialValido = esRangoCoordenadas(lat, lng);
    final vistaPrevia = preview;
    final datosRuta = vistaPrevia == null
        ? null
        : construirDatosMapaRuta(vistaPrevia);

    Widget pagina = ChooseOnMapScreen(
      configuration: ChooseOnMapConfiguration(
        title: 'Seleccionar $etiqueta',
        confirmButtonText: 'Confirmar ubicación',
        initialLatitude: inicialValido ? lat : null,
        initialLongitude: inicialValido ? lng : null,
        initialZoom: datosRuta?.camera.zoom,
      ),
    );
    if (datosRuta != null) {
      final manager = MapEngineManager.read(context);
      pagina = ChangeNotifierProvider(
        create: (_) => crearManagerMapaPicker(
          manager: manager,
          layer: datosRuta.layer,
          camera: datosRuta.camera,
        ),
        child: pagina,
      );
    }
    if (vistaPrevia != null) {
      pagina = ResumenMapaRutaOverlay(preview: vistaPrevia, child: pagina);
    }

    final resultado = await Navigator.of(context).push<MapLocationResult>(
      MaterialPageRoute<MapLocationResult>(builder: (_) => pagina),
    );
    if (resultado != null && context.mounted) {
      _aplicar(resultado.latitude, resultado.longitude);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.my_location, color: Colors.green),
          tooltip: 'Usar ubicación actual de $etiqueta',
          onPressed: () => _usarUbicacionActual(context),
        ),
        IconButton(
          icon: const Icon(Icons.map_outlined, color: Colors.blue),
          tooltip: 'Elegir $etiqueta en el mapa',
          onPressed: () => _elegirEnMapa(context),
        ),
      ],
    );
  }
}
