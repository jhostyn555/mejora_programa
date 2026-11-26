import 'package:flutter/material.dart';

import 'admin_service.dart';
import 'linea_ruta_form_dialog.dart';
import 'parada.dart';
import 'punto_control.dart';
import 'ruta_form_datos.dart';
import 'ruta_historial.dart';
import 'ruta_preview.dart';

abstract interface class RutaHistorialDataSource {
  Future<List<LineaConRutasHistorial>> getLineasConRutasAlternas();

  Future<List<RutaHistorial>> getRutasDeLinea({required int idLinea});

  Future<List<Map<String, dynamic>>> getPuntosRuta(int idRuta);

  Future<List<ParadaInput>> getParadasLinea(int idLinea);

  Future<void> updateRutaConPuntos({
    required int idRuta,
    required RutaHistorial ruta,
    required RutaPreview rutaPreview,
  });
}

class AdminRutaHistorialDataSource implements RutaHistorialDataSource {
  AdminRutaHistorialDataSource(this._service);

  final AdminService _service;

  @override
  Future<List<LineaConRutasHistorial>> getLineasConRutasAlternas() =>
      _service.getLineasConRutasAlternas();

  @override
  Future<List<RutaHistorial>> getRutasDeLinea({required int idLinea}) =>
      _service.getRutasDeLinea(idLinea: idLinea);

  @override
  Future<List<Map<String, dynamic>>> getPuntosRuta(int idRuta) =>
      _service.getPuntosRuta(idRuta);

  @override
  Future<List<ParadaInput>> getParadasLinea(int idLinea) =>
      _service.getParadas(idLinea);

  @override
  Future<void> updateRutaConPuntos({
    required int idRuta,
    required RutaHistorial ruta,
    required RutaPreview rutaPreview,
  }) => _service.updateRutaConPuntos(
    idRuta: idRuta,
    ruta: ruta,
    rutaPreview: rutaPreview,
  );
}

class RutaHistorialScreen extends StatefulWidget {
  RutaHistorialScreen({super.key, RutaHistorialDataSource? source})
    : source = source ?? AdminRutaHistorialDataSource(AdminService.instance);

  final RutaHistorialDataSource source;

  @override
  State<RutaHistorialScreen> createState() => _RutaHistorialScreenState();
}

class _RutaHistorialScreenState extends State<RutaHistorialScreen> {
  List<LineaConRutasHistorial> _lineas = const [];
  bool _cargando = true;
  String? _error;
  final _busquedaController = TextEditingController();
  String _filtro = '';

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _busquedaController.dispose();
    super.dispose();
  }

  List<LineaConRutasHistorial> get _lineasVisibles {
    final termino = _filtro.trim().toLowerCase();
    if (termino.isEmpty) return _lineas;
    return _lineas
        .where(
          (linea) =>
              linea.nombreLinea.toLowerCase().contains(termino) ||
              linea.rutas.any(
                (ruta) => ruta.nombreRuta.toLowerCase().contains(termino),
              ),
        )
        .toList();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final lineas = await widget.source.getLineasConRutasAlternas();
      if (!mounted) return;
      setState(() {
        _lineas = lineas;
        _cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudieron cargar las rutas alternas: $e';
        _cargando = false;
      });
    }
  }

  void _mensaje(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rutas Alternas'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar',
            onPressed: _cargar,
          ),
        ],
      ),
      body: _contenido(),
    );
  }

  Widget _contenido() {
    if (_cargando) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(onPressed: _cargar, child: const Text('Reintentar')),
            ],
          ),
        ),
      );
    }
    if (_lineas.isEmpty) {
      return const Center(
        child: Text('No hay líneas con ruta alterna registradas.'),
      );
    }

    final visibles = _lineasVisibles;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _busquedaController,
                  decoration: const InputDecoration(
                    labelText: 'Buscar línea por nombre',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (value) => setState(() => _filtro = value),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${visibles.length} de ${_lineas.length}',
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
            ],
          ),
        ),
        Expanded(
          child: visibles.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'No se encontraron líneas con "${_filtro.trim()}"',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: visibles.length,
                  itemBuilder: (context, index) =>
                      _tarjetaLinea(visibles[index]),
                ),
        ),
      ],
    );
  }

  Widget _tarjetaLinea(LineaConRutasHistorial linea) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              linea.nombreLinea,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final ruta in linea.rutas)
                  Chip(
                    label: Text('${ruta.tipo.etiqueta}: ${ruta.nombreRuta}'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: () => _abrirSelector(linea),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Editar ruta'),
                  ),
                  FilledButton.icon(
                    onPressed: () => _abrirSelector(linea),
                    icon: const Icon(Icons.swap_horiz),
                    label: const Text('Cambiar rutas'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _abrirSelector(LineaConRutasHistorial linea) async {
    List<RutaHistorial> rutas;
    try {
      rutas = await widget.source.getRutasDeLinea(idLinea: linea.idLinea);
    } catch (e) {
      _mensaje('No se pudieron cargar las rutas: $e');
      return;
    }
    if (!mounted || rutas.isEmpty) {
      if (mounted) _mensaje('Esta línea no tiene rutas registradas.');
      return;
    }

    final ruta = await showDialog<RutaHistorial>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Rutas de ${linea.nombreLinea}'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: rutas.length,
            itemBuilder: (context, index) {
              final opcion = rutas[index];
              return ListTile(
                title: Text('${opcion.tipo.etiqueta}: ${opcion.nombreRuta}'),
                subtitle: Text(opcion.activo ? 'Activa' : 'Inactiva'),
                onTap: () => Navigator.pop(ctx, opcion),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );
    if (ruta == null) return;
    await _editarRuta(linea, ruta);
  }

  Future<void> _editarRuta(
    LineaConRutasHistorial linea,
    RutaHistorial ruta,
  ) async {
    List<Map<String, dynamic>> puntos;
    try {
      puntos = await widget.source.getPuntosRuta(ruta.idRuta);
    } catch (e) {
      _mensaje('No se pudo cargar el trazado de la ruta: $e');
      return;
    }
    if (!mounted) return;

    List<ParadaInput> paradasPrograma;
    try {
      paradasPrograma = await widget.source.getParadasLinea(linea.idLinea);
    } catch (e) {
      _mensaje('No se pudieron cargar las paradas del programa: $e');
      return;
    }
    if (!mounted) return;

    late final RutaFormDatos datos;
    try {
      final guardadas = RutaFormDatos.fromRutaLinea(puntos);
      datos = guardadas.copyWith(
        paradas: combinarParadasRutaConPrograma(
          paradasRuta: guardadas.paradas,
          paradasPrograma: paradasPrograma,
        ),
      );
    } catch (_) {
      try {
        datos = RutaFormDatos.fromParadasPrograma(
          paradas: paradasPrograma,
          origenNombre: linea.origenNombre,
          destinoNombre: linea.destinoNombre,
          latitudOrigen: linea.latitudOrigen,
          longitudOrigen: linea.longitudOrigen,
          latitudDestino: linea.latitudDestino,
          longitudDestino: linea.longitudDestino,
        );
      } catch (e) {
        _mensaje('El trazado guardado de la ruta no es válido: $e');
        return;
      }
    }

    final data = await LineaRutaFormDialog.show(
      context: context,
      title: 'Editar ruta ${ruta.tipo.etiqueta}',
      nombre: linea.nombreLinea,
      descripcion: _descripcionUsuario(ruta.descripcionTrazado),
      origenNombre: datos.origenNombre,
      destinoNombre: datos.destinoNombre,
      latitudOrigen: numeroTexto(datos.latitudOrigen),
      longitudOrigen: numeroTexto(datos.longitudOrigen),
      latitudDestino: numeroTexto(datos.latitudDestino),
      longitudDestino: numeroTexto(datos.longitudDestino),
      puntosControlIniciales: datos.puntosControl,
      paradasIniciales: datos.paradas,
      editarRuta: true,
      nombreRuta: ruta.nombreRuta,
    );
    if (data == null || !mounted) return;

    final preview = data['ruta'] as RutaPreview?;
    if (preview == null) return;

    final conservarTrazado =
        datos.puntosCrudos.isNotEmpty && _mismoTrazado(data, datos);
    final previewGuardado = conservarTrazado
        ? RutaPreview(
            nombreLinea: preview.nombreLinea,
            nombreRuta: preview.nombreRuta,
            origenNombre: preview.origenNombre,
            destinoNombre: preview.destinoNombre,
            latitudOrigen: preview.latitudOrigen,
            longitudOrigen: preview.longitudOrigen,
            latitudDestino: preview.latitudDestino,
            longitudDestino: preview.longitudDestino,
            paradas: preview.paradas,
            ida: preview.ida,
            vuelta: preview.vuelta,
            puntosControl: preview.puntosControl,
            descripcionTrazado: preview.descripcionTrazado,
            puntosCrudos: datos.puntosCrudos,
          )
        : preview;

    try {
      await widget.source.updateRutaConPuntos(
        idRuta: ruta.idRuta,
        ruta: ruta,
        rutaPreview: previewGuardado,
      );
      await _cargar();
      _mensaje('Ruta actualizada correctamente');
    } catch (e) {
      _mensaje('No se pudo actualizar la ruta: $e');
    }
  }
}

bool _mismoTrazado(Map<String, dynamic> data, RutaFormDatos datos) {
  bool texto(Object? valor, String esperado) =>
      (valor as String?)?.trim() == esperado.trim();
  bool numero(Object? valor, double? esperado) =>
      (valor as num?)?.toDouble() == esperado;

  final paradas = data['paradas'] as List<ParadaInput>;
  final controles = data['puntos_control'] as List<PuntoControlInput>;
  if (paradas.length != datos.paradas.length ||
      controles.length != datos.puntosControl.length) {
    return false;
  }

  for (var i = 0; i < paradas.length; i++) {
    final actual = paradas[i];
    final inicial = datos.paradas[i];
    if (actual.nombre.trim() != inicial.nombre.trim() ||
        actual.latitud != inicial.latitud ||
        actual.longitud != inicial.longitud) {
      return false;
    }
  }
  for (var i = 0; i < controles.length; i++) {
    final actual = controles[i];
    final inicial = datos.puntosControl[i];
    if (actual.nombre.trim() != inicial.nombre.trim() ||
        actual.latitud != inicial.latitud ||
        actual.longitud != inicial.longitud) {
      return false;
    }
  }

  return texto(data['origen_nombre'], datos.origenNombre) &&
      texto(data['destino_nombre'], datos.destinoNombre) &&
      numero(data['latitud_origen'], datos.latitudOrigen) &&
      numero(data['longitud_origen'], datos.longitudOrigen) &&
      numero(data['latitud_destino'], datos.latitudDestino) &&
      numero(data['longitud_destino'], datos.longitudDestino);
}

String _descripcionUsuario(String? descripcion) {
  final texto = descripcion?.trim() ?? '';
  final indice = texto.indexOf('Ida: ');
  if (indice < 0) return texto;
  return texto
      .substring(0, indice)
      .replaceFirst(RegExp(r'\s+\|\s*$'), '')
      .trim();
}
