import 'package:flutter/material.dart';
import 'package:trufi_core_search_locations/trufi_core_search_locations.dart';

import 'autocompletado_nombre_service.dart';
import 'linea_dropdown_item.dart';
import 'parada.dart';
import 'parada_row.dart';
import 'punto_control.dart';
import 'punto_control_row.dart';
import 'ruta_alterna_linea_selector.dart';
import 'ruta_mapa_datos.dart';
import 'ruta_mapa_dialog.dart';
import 'ruta_preview.dart';
import 'ruta_preview_dialog.dart';
import 'ubicacion_acciones.dart';

String numeroTexto(Object? value) {
  if (value == null) return '';
  return value.toString();
}

class _PuntoCtrl {
  final TextEditingController nombre;
  final TextEditingController lat;
  final TextEditingController lng;

  _PuntoCtrl({
    String nombreTexto = '',
    String latTexto = '',
    String lngTexto = '',
  }) : nombre = TextEditingController(text: nombreTexto),
       lat = TextEditingController(text: latTexto),
       lng = TextEditingController(text: lngTexto);

  void dispose() {
    nombre.dispose();
    lat.dispose();
    lng.dispose();
  }
}

class _ParadaCtrl {
  final TextEditingController nombre;
  final TextEditingController lat;
  final TextEditingController lng;

  _ParadaCtrl({
    String nombreTexto = '',
    String latTexto = '',
    String lngTexto = '',
  }) : nombre = TextEditingController(text: nombreTexto),
       lat = TextEditingController(text: latTexto),
       lng = TextEditingController(text: lngTexto);

  void dispose() {
    nombre.dispose();
    lat.dispose();
    lng.dispose();
  }
}

class LineaRutaFormDialog extends StatefulWidget {
  final String title;
  final String nombre;
  final String descripcion;
  final String origenNombre;
  final String destinoNombre;
  final String latitudOrigen;
  final String longitudOrigen;
  final String latitudDestino;
  final String longitudDestino;
  final List<PuntoControlInput> puntosControlIniciales;
  final List<ParadaInput> paradasIniciales;
  final bool crearRuta;
  final bool rutaAlterna;
  final bool editarRuta;
  final String? nombreRuta;
  final List<LineaDropdownItem> lineasParaAlterna;

  const LineaRutaFormDialog({
    super.key,
    required this.title,
    this.nombre = '',
    this.descripcion = '',
    this.origenNombre = '',
    this.destinoNombre = '',
    this.latitudOrigen = '',
    this.longitudOrigen = '',
    this.latitudDestino = '',
    this.longitudDestino = '',
    this.puntosControlIniciales = const [],
    this.paradasIniciales = const [],
    this.crearRuta = false,
    this.rutaAlterna = false,
    this.editarRuta = false,
    this.nombreRuta,
    this.lineasParaAlterna = const [],
  });

  static Future<Map<String, dynamic>?> show({
    required BuildContext context,
    required String title,
    String nombre = '',
    String descripcion = '',
    String origenNombre = '',
    String destinoNombre = '',
    String latitudOrigen = '',
    String longitudOrigen = '',
    String latitudDestino = '',
    String longitudDestino = '',
    List<PuntoControlInput> puntosControlIniciales = const [],
    List<ParadaInput> paradasIniciales = const [],
    bool crearRuta = false,
    bool rutaAlterna = false,
    bool editarRuta = false,
    String? nombreRuta,
    List<LineaDropdownItem> lineasParaAlterna = const [],
  }) {
    return showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => LineaRutaFormDialog(
        title: title,
        nombre: nombre,
        descripcion: descripcion,
        origenNombre: origenNombre,
        destinoNombre: destinoNombre,
        latitudOrigen: latitudOrigen,
        longitudOrigen: longitudOrigen,
        latitudDestino: latitudDestino,
        longitudDestino: longitudDestino,
        puntosControlIniciales: puntosControlIniciales,
        paradasIniciales: paradasIniciales,
        crearRuta: crearRuta,
        rutaAlterna: rutaAlterna,
        editarRuta: editarRuta,
        nombreRuta: nombreRuta,
        lineasParaAlterna: lineasParaAlterna,
      ),
    );
  }

  @override
  State<LineaRutaFormDialog> createState() => _LineaRutaFormDialogState();
}

class _LineaRutaFormDialogState extends State<LineaRutaFormDialog> {
  late final TextEditingController nombreCtrl;
  late final TextEditingController descCtrl;
  late final TextEditingController origenCtrl;
  late final TextEditingController destinoCtrl;
  late final TextEditingController latOrigenCtrl;
  late final TextEditingController lngOrigenCtrl;
  late final TextEditingController latDestinoCtrl;
  late final TextEditingController lngDestinoCtrl;
  late final PhotonSearchService photon;
  late final AutocompletadoNombreService autocompletado;

  LineaDropdownItem? lineaBase;
  final puntosCtrl = <_PuntoCtrl>[];
  final todosLosCtrl = <_PuntoCtrl>[];
  final paradasCtrl = <_ParadaCtrl>[];
  final todasLasParadasCtrl = <_ParadaCtrl>[];

  @override
  void initState() {
    super.initState();
    nombreCtrl = TextEditingController(text: widget.nombre);
    descCtrl = TextEditingController(text: widget.descripcion);
    origenCtrl = TextEditingController(text: widget.origenNombre);
    destinoCtrl = TextEditingController(text: widget.destinoNombre);
    latOrigenCtrl = TextEditingController(text: widget.latitudOrigen);
    lngOrigenCtrl = TextEditingController(text: widget.longitudOrigen);
    latDestinoCtrl = TextEditingController(text: widget.latitudDestino);
    lngDestinoCtrl = TextEditingController(text: widget.longitudDestino);

    photon = PhotonSearchService(baseUrl: 'https://photon.trufi.app');
    autocompletado = AutocompletadoNombreService(reverseGeocoder: photon);

    if (!widget.rutaAlterna) {
      observarNombres(
        nombre: origenCtrl,
        latitud: latOrigenCtrl,
        longitud: lngOrigenCtrl,
      );
      observarNombres(
        nombre: destinoCtrl,
        latitud: latDestinoCtrl,
        longitud: lngDestinoCtrl,
      );
    }

    for (final p in widget.puntosControlIniciales) {
      agregarPunto(
        nombreTexto: p.nombre,
        latTexto: numeroTexto(p.latitud),
        lngTexto: numeroTexto(p.longitud),
      );
    }

    if (widget.paradasIniciales.isEmpty) {
      agregarParada();
    } else {
      for (final p in widget.paradasIniciales) {
        agregarParada(
          nombreTexto: p.nombre,
          latTexto: numeroTexto(p.latitud),
          lngTexto: numeroTexto(p.longitud),
        );
      }
    }
  }

  @override
  void dispose() {
    autocompletado.dispose();
    photon.dispose();
    nombreCtrl.dispose();
    descCtrl.dispose();
    origenCtrl.dispose();
    destinoCtrl.dispose();
    latOrigenCtrl.dispose();
    lngOrigenCtrl.dispose();
    latDestinoCtrl.dispose();
    lngDestinoCtrl.dispose();
    for (final punto in todosLosCtrl) {
      punto.dispose();
    }
    for (final parada in todasLasParadasCtrl) {
      parada.dispose();
    }
    super.dispose();
  }

  void observarNombres({
    required TextEditingController nombre,
    required TextEditingController latitud,
    required TextEditingController longitud,
  }) {
    autocompletado.observar(
      nombre: nombre,
      latitud: latitud,
      longitud: longitud,
    );
  }

  void agregarParada({
    String nombreTexto = '',
    String latTexto = '',
    String lngTexto = '',
  }) {
    final parada = _ParadaCtrl(
      nombreTexto: nombreTexto,
      latTexto: latTexto,
      lngTexto: lngTexto,
    );
    paradasCtrl.add(parada);
    todasLasParadasCtrl.add(parada);
    observarNombres(
      nombre: parada.nombre,
      latitud: parada.lat,
      longitud: parada.lng,
    );
  }

  void agregarPunto({
    String nombreTexto = '',
    String latTexto = '',
    String lngTexto = '',
  }) {
    final punto = _PuntoCtrl(
      nombreTexto: nombreTexto,
      latTexto: latTexto,
      lngTexto: lngTexto,
    );
    puntosCtrl.add(punto);
    todosLosCtrl.add(punto);
    observarNombres(
      nombre: punto.nombre,
      latitud: punto.lat,
      longitud: punto.lng,
    );
  }

  Map<String, dynamic>? datosValidados() {
    if (widget.rutaAlterna && lineaBase == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Selecciona la línea base')));
      return null;
    }
    if (nombreCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El nombre de la línea es obligatorio')),
      );
      return null;
    }
    final maxNombre = widget.rutaAlterna || widget.editarRuta
        ? maxNombreRutaAlterna
        : maxNombreLineaConRuta;
    if (nombreCtrl.text.trim().length > maxNombre) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'El nombre de la línea no puede superar $maxNombre caracteres',
          ),
        ),
      );
      return null;
    }
    final errorUbicacion = validarUbicacionRuta(
      origen: origenCtrl.text,
      destino: destinoCtrl.text,
    );
    if (errorUbicacion != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(errorUbicacion)));
      return null;
    }
    final latO = parseCoordenada(latOrigenCtrl.text);
    final lngO = parseCoordenada(lngOrigenCtrl.text);
    final latD = parseCoordenada(latDestinoCtrl.text);
    final lngD = parseCoordenada(lngDestinoCtrl.text);
    bool rangoOpcionalValido(double? lat, double? lng) =>
        (lat == null || (lat >= -90 && lat <= 90)) &&
        (lng == null || (lng >= -180 && lng <= 180));
    if (!coordenadaTextoValida(latOrigenCtrl.text) ||
        !coordenadaTextoValida(lngOrigenCtrl.text) ||
        !coordenadaTextoValida(latDestinoCtrl.text) ||
        !coordenadaTextoValida(lngDestinoCtrl.text) ||
        !rangoOpcionalValido(latO, lngO) ||
        !rangoOpcionalValido(latD, lngD)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Coordenadas inválidas: la latitud debe estar entre -90 y 90, '
            'y la longitud entre -180 y 180.',
          ),
        ),
      );
      return null;
    }
    final puntos = <PuntoControlInput>[];
    for (final punto in puntosCtrl) {
      if (puntoControlVacio(
        nombre: punto.nombre.text,
        latitud: punto.lat.text,
        longitud: punto.lng.text,
      )) {
        continue;
      }
      final error = validarTextoPuntoControl(
        nombre: punto.nombre.text,
        latitud: punto.lat.text,
        longitud: punto.lng.text,
      );
      if (error != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error)));
        return null;
      }
      puntos.add(
        PuntoControlInput(
          nombre: punto.nombre.text.trim(),
          latitud: parseCoordenada(punto.lat.text)!,
          longitud: parseCoordenada(punto.lng.text)!,
        ),
      );
    }
    final errorPuntos = validarPuntosControl(puntos);
    if (errorPuntos != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(errorPuntos)));
      return null;
    }
    final paradas = <ParadaInput>[];
    for (final parada in paradasCtrl) {
      final error = validarTextoParada(
        nombre: parada.nombre.text,
        latitud: parada.lat.text,
        longitud: parada.lng.text,
      );
      if (error != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error)));
        return null;
      }
      paradas.add(
        ParadaInput(
          nombre: parada.nombre.text.trim(),
          latitud: parseCoordenada(parada.lat.text)!,
          longitud: parseCoordenada(parada.lng.text)!,
        ),
      );
    }
    final errorParadas = validarParadas(paradas);
    if (errorParadas != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(errorParadas)));
      return null;
    }
    return {
      'nombre': nombreCtrl.text.trim(),
      if (widget.rutaAlterna) 'id_linea': lineaBase!.idLinea,
      'descripcion': descCtrl.text.trim(),
      'origen_nombre': origenCtrl.text.trim(),
      'destino_nombre': destinoCtrl.text.trim(),
      'latitud_origen': latO,
      'longitud_origen': lngO,
      'latitud_destino': latD,
      'longitud_destino': lngD,
      'puntos_control': puntos,
      'paradas': paradas,
    };
  }

  RutaPreview? previewValidada(Map<String, dynamic> data) {
    final preview = construirRutaPreview(
      nombreLinea: data['nombre'] as String,
      origenNombre: data['origen_nombre'] as String,
      destinoNombre: data['destino_nombre'] as String,
      latitudOrigen: data['latitud_origen'] as double?,
      longitudOrigen: data['longitud_origen'] as double?,
      latitudDestino: data['latitud_destino'] as double?,
      longitudDestino: data['longitud_destino'] as double?,
      paradas: data['paradas'] as List<ParadaInput>,
      nombreRuta:
          widget.nombreRuta ??
          (widget.rutaAlterna ? data['nombre'] as String : null),
      puntosControl: widget.rutaAlterna || widget.editarRuta
          ? data['puntos_control'] as List<PuntoControlInput>
          : const [],
      descripcion: widget.rutaAlterna || widget.editarRuta
          ? data['descripcion'] as String
          : null,
    );
    final errorRuta = validarRutaPreview(
      nombreLinea: preview.nombreLinea,
      origenNombre: preview.origenNombre,
      destinoNombre: preview.destinoNombre,
      paradas: preview.paradas,
      maxNombreLinea: widget.rutaAlterna || widget.editarRuta
          ? maxNombreRutaAlterna
          : maxNombreLineaConRuta,
    );
    if (errorRuta != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(errorRuta)));
      return null;
    }
    return preview;
  }

  RutaPreview previewParaPicker() {
    double? coordenada(String texto, double minimo, double maximo) {
      final valor = parseCoordenada(texto);
      if (valor == null || valor < minimo || valor > maximo) return null;
      return valor;
    }

    final paradas = <ParadaInput>[];
    for (final parada in paradasCtrl) {
      final latitud = coordenada(parada.lat.text, -90, 90);
      final longitud = coordenada(parada.lng.text, -180, 180);
      if (latitud == null || longitud == null) continue;
      paradas.add(
        ParadaInput(
          nombre: parada.nombre.text.trim(),
          latitud: latitud,
          longitud: longitud,
        ),
      );
    }

    final puntosControl = <PuntoControlInput>[];
    for (final punto in puntosCtrl) {
      final latitud = coordenada(punto.lat.text, -90, 90);
      final longitud = coordenada(punto.lng.text, -180, 180);
      if (latitud == null || longitud == null) continue;
      puntosControl.add(
        PuntoControlInput(
          nombre: punto.nombre.text.trim(),
          latitud: latitud,
          longitud: longitud,
        ),
      );
    }

    return construirRutaPreview(
      nombreLinea: nombreCtrl.text.trim(),
      origenNombre: origenCtrl.text.trim(),
      destinoNombre: destinoCtrl.text.trim(),
      latitudOrigen: coordenada(latOrigenCtrl.text, -90, 90),
      longitudOrigen: coordenada(lngOrigenCtrl.text, -180, 180),
      latitudDestino: coordenada(latDestinoCtrl.text, -90, 90),
      longitudDestino: coordenada(lngDestinoCtrl.text, -180, 180),
      paradas: paradas,
      nombreRuta:
          widget.nombreRuta ??
          (widget.rutaAlterna ? nombreCtrl.text.trim() : null),
      puntosControl: widget.rutaAlterna || widget.editarRuta
          ? puntosControl
          : const [],
      descripcion: widget.rutaAlterna || widget.editarRuta
          ? descCtrl.text
          : null,
    );
  }

  Widget campoUbicacion({
    required String titulo,
    required TextEditingController nombreCtrl,
    required TextEditingController latCtrl,
    required TextEditingController lngCtrl,
    bool soloLectura = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        TextField(
          controller: nombreCtrl,
          readOnly: soloLectura,
          decoration: InputDecoration(
            labelText: 'Nombre del punto ($titulo)',
            hintText: titulo == 'Origen'
                ? 'Ej. Plaza 14 de Septiembre'
                : 'Ej. Coronilla',
            helperText: soloLectura
                ? 'Tomado de la línea base'
                : 'Se completa desde las coordenadas si se deja vacío',
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: latCtrl,
                readOnly: soloLectura,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Latitud',
                  hintText: '-17.3895',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: lngCtrl,
                readOnly: soloLectura,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Longitud',
                  hintText: '-66.1568',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
          ],
        ),
        if (!soloLectura) ...[
          const SizedBox(height: 4),
          UbicacionAcciones(
            etiqueta: titulo.toLowerCase(),
            latCtrl: latCtrl,
            lngCtrl: lngCtrl,
            preview: previewParaPicker(),
          ),
        ],
      ],
    );
  }

  Widget vistaRutaBidireccional({
    required TextEditingController origenCtrl,
    required TextEditingController destinoCtrl,
  }) {
    return AnimatedBuilder(
      animation: Listenable.merge([origenCtrl, destinoCtrl]),
      builder: (ctx, _) {
        final origen = origenCtrl.text.trim().isEmpty
            ? 'Origen'
            : origenCtrl.text.trim();
        final destino = destinoCtrl.text.trim().isEmpty
            ? 'Destino'
            : destinoCtrl.text.trim();
        final theme = Theme.of(ctx);
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.arrow_forward, size: 16),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Ida: $origen → $destino')),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.arrow_back, size: 16),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Vuelta: $destino → $origen')),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 700;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: wide ? 680 : double.infinity,
          maxHeight: size.height * 0.9,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: 'Cerrar',
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.rutaAlterna) ...[
                        RutaAlternaLineaSelector(
                          lineas: widget.lineasParaAlterna,
                          seleccionada: lineaBase,
                          onChanged: (linea) {
                            setState(() {
                              lineaBase = linea;
                              nombreCtrl.text = linea?.nombreLinea ?? '';
                              origenCtrl.text = linea?.origenNombre ?? '';
                              destinoCtrl.text = linea?.destinoNombre ?? '';
                              latOrigenCtrl.text = numeroTexto(
                                linea?.latitudOrigen,
                              );
                              lngOrigenCtrl.text = numeroTexto(
                                linea?.longitudOrigen,
                              );
                              latDestinoCtrl.text = numeroTexto(
                                linea?.latitudDestino,
                              );
                              lngDestinoCtrl.text = numeroTexto(
                                linea?.longitudDestino,
                              );
                            });
                          },
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (!widget.rutaAlterna) ...[
                        TextField(
                          controller: nombreCtrl,
                          autofocus: true,
                          readOnly: widget.editarRuta,
                          decoration: const InputDecoration(
                            labelText: 'Nombre de la línea',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      TextField(
                        controller: descCtrl,
                        maxLines: 4,
                        minLines: 3,
                        keyboardType: TextInputType.multiline,
                        decoration: const InputDecoration(
                          labelText: 'Descripción',
                          alignLabelWithHint: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Ubicación de la ruta',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'La ruta es bidireccional: estos dos puntos se '
                        'usan como origen y destino según el sentido del '
                        'viaje. Los nombres son obligatorios; las '
                        'coordenadas (WGS84) son opcionales.',
                        style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                      ),
                      const SizedBox(height: 16),
                      campoUbicacion(
                        titulo: 'Origen',
                        nombreCtrl: origenCtrl,
                        latCtrl: latOrigenCtrl,
                        lngCtrl: lngOrigenCtrl,
                        soloLectura: widget.rutaAlterna,
                      ),
                      const SizedBox(height: 20),
                      campoUbicacion(
                        titulo: 'Destino',
                        nombreCtrl: destinoCtrl,
                        latCtrl: latDestinoCtrl,
                        lngCtrl: lngDestinoCtrl,
                        soloLectura: widget.rutaAlterna,
                      ),
                      const SizedBox(height: 16),
                      vistaRutaBidireccional(
                        origenCtrl: origenCtrl,
                        destinoCtrl: destinoCtrl,
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Puntos de control (opcional)',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Ubicaciones donde el personal de control revisa '
                        'a los pasajeros antes de llegar al destino. '
                        'Puedes no registrar ninguno.',
                        style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                      ),
                      const SizedBox(height: 12),
                      ...puntosCtrl.asMap().entries.map((entry) {
                        final index = entry.key;
                        final punto = entry.value;
                        return PuntoControlRow(
                          numero: index + 1,
                          nombreCtrl: punto.nombre,
                          latCtrl: punto.lat,
                          lngCtrl: punto.lng,
                          preview: previewParaPicker(),
                          onRemove: () {
                            autocompletado.dejarDeObservar(
                              nombre: punto.nombre,
                            );
                            setState(() {
                              puntosCtrl.remove(punto);
                            });
                          },
                        );
                      }),
                      TextButton.icon(
                        onPressed: () {
                          setState(() => agregarPunto());
                        },
                        icon: const Icon(Icons.add),
                        label: const Text('Agregar punto de control'),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Paradas (obligatorio)',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Paradas intermedias de la línea, sin incluir el '
                        'origen ni el destino. Debe registrar al menos '
                        'una.',
                        style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Paradas del programa: ${paradasCtrl.length}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.indigo,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ...paradasCtrl.asMap().entries.map((entry) {
                        final index = entry.key;
                        final parada = entry.value;
                        return ParadaRow(
                          numero: index + 1,
                          nombreCtrl: parada.nombre,
                          latCtrl: parada.lat,
                          lngCtrl: parada.lng,
                          puedeEliminar: paradasCtrl.length > 1,
                          preview: previewParaPicker(),
                          onRemove: () {
                            autocompletado.dejarDeObservar(
                              nombre: parada.nombre,
                            );
                            setState(() {
                              paradasCtrl.remove(parada);
                            });
                          },
                        );
                      }),
                      TextButton.icon(
                        onPressed: () {
                          setState(() => agregarParada());
                        },
                        icon: const Icon(Icons.add),
                        label: const Text('Agregar parada'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancelar'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final data = datosValidados();
                      if (data == null) return;
                      final preview = previewValidada(data);
                      if (preview == null) return;
                      final datosMapa = construirDatosMapaRuta(preview);
                      if (datosMapa.cantidadPuntos < 2) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Se necesitan al menos dos coordenadas válidas para ver el trazado',
                            ),
                          ),
                        );
                        return;
                      }
                      final confirmado = await showRutaMapaDialog(
                        context: context,
                        preview: preview,
                        datos: datosMapa,
                      );
                      if (!context.mounted || confirmado != true) return;
                      final confirmadoTexto = await showRutaPreviewDialog(
                        context: context,
                        preview: preview,
                      );
                      if (!context.mounted || confirmadoTexto != true) return;
                      data['ruta'] = preview;
                      Navigator.pop(context, data);
                    },
                    icon: const Icon(Icons.map_outlined),
                    label: const Text('Ver mapa'),
                  ),
                  FilledButton(
                    onPressed: () async {
                      final data = datosValidados();
                      if (data == null) return;
                      if (widget.crearRuta || widget.editarRuta) {
                        final preview = previewValidada(data);
                        if (preview == null) return;
                        if (widget.crearRuta) {
                          final confirmado = await showRutaPreviewDialog(
                            context: context,
                            preview: preview,
                          );
                          if (!context.mounted || confirmado != true) return;
                        }
                        data['ruta'] = preview;
                      }
                      Navigator.pop(context, data);
                    },
                    child: Text(widget.crearRuta ? 'Crear ruta' : 'Guardar'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
